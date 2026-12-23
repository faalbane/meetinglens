import Foundation
import Synchronization
import Testing
@testable import MeetingLens

/// A library in a temporary folder that saves only when told to.
@MainActor
private func library(in folder: TemporaryFolder) -> Library {
    Library(store: MeetingStore(folder: folder.url, trash: { try FileManager.default.removeItem(at: $0) }), delay: .seconds(60))
}

@MainActor
struct RecordingSessionTests {
    private let folder = TemporaryFolder()
    private let time = HandClock()

    private func session(_ script: [Speaker: String], refusal: RecordingError? = nil) -> (session: RecordingSession, library: Library, source: () -> FakeSource) {
        let library = library(in: folder)
        let sources = Mutex<[FakeSource]>([])
        let recorder = Recorder(clock: time.meetingClock, engine: { FakeEngine(script) }) { _ in
            let source = FakeSource(refusal: refusal)
            sources.withLock { $0.append(source) }
            return source
        }
        return (RecordingSession(recorder: recorder, library: library), library, { sources.withLock { $0.first! } })
    }

    private func play(_ source: FakeSource, _ seconds: TimeInterval) {
        source.play(sound(seconds, at: time.now))
        time.advance(seconds)
    }

    @Test func savesWhatIsSaid() async throws {
        let (session, library, source) = session([.you: "First second"])
        var finished: [UUID] = []
        session.onFinish = { finished.append($0) }
        var new = Meeting(title: "Weekly", started: tuesday, language: "en_US")
        new.ownNotes = "Typed before"
        await session.start(new)
        #expect(session.meeting == new.id)
        #expect(library.meetings.map(\.status) == [.recording])
        play(source(), 1)
        time.advance(3)
        play(source(), 1)
        // The first sentence is final now. It has to survive a crash.
        #expect(await eventually { library.meetings[0].segments.map(\.text) == ["First"] })
        library.update(new.id) { $0.ownNotes += " and after" }
        await session.stop()
        let saved = library.meetings[0]
        #expect(saved.status == .finished && saved.length == 5 && saved.title == "Weekly" && saved.ownNotes == "Typed before and after")
        #expect(saved.segments.map(\.text) == ["First", "second"])
        #expect(finished == [new.id])
        #expect(session.meeting == nil)
    }

    @Test func leavesNothingBehindWhenItCannotStart() async {
        let (session, library, _) = session([:], refusal: .microphoneRefused)
        await session.start(Meeting(started: tuesday, language: "en_US"))
        #expect(session.recorder.state == .failed(.microphoneRefused))
        #expect(library.meetings.isEmpty && session.meeting == nil)
    }

    @Test func forgetsAStartByMistake() async {
        let (session, library, source) = session([:])
        await session.start(Meeting(started: tuesday, language: "en_US"))
        library.flush()
        #expect(folder.names.count == 1)
        play(source(), 2)
        await session.stop()
        #expect(library.meetings.isEmpty)
        #expect(folder.names.isEmpty)
    }

    @Test func keepsALongRecordingWithoutWords() async {
        let (session, library, source) = session([:])
        await session.start(Meeting(started: tuesday, language: "en_US"))
        play(source(), 60)
        await session.stop()
        #expect(library.meetings.count == 1)
    }
}

@MainActor
struct NotesDeskTests {
    private let folder = TemporaryFolder()

    private final class Office {
        let library: Library
        var tried: [UUID] = []
        var isPro = false
        var offers = 0
        var model: any TextModel = FakeModel()
        var problem: (any Error)?
        private(set) var desk: NotesDesk!

        @MainActor init(_ library: Library) {
            self.library = library
            desk = NotesDesk(library: library, access: { [unowned self] in Access(isPro: isPro, tried: tried) }) { [unowned self] _ in
                if let problem { throw problem }
                return model
            }
            desk.onOffer = { [unowned self] in offers += 1 }
            desk.onAIUsed = { [unowned self] id in if !tried.contains(id) { tried.append(id) } }
        }
    }

    private func office(_ meetings: Meeting...) -> Office {
        let library = library(in: folder)
        meetings.forEach(library.add)
        return Office(library)
    }

    private let talk = meeting("", (.others, "Can you send the plan?"), (.you, "I will send the plan by Friday."))

    @Test func highlightsAreAlwaysFree() async {
        let office = office(talk)
        office.tried = [UUID(), UUID(), UUID()]
        office.desk.makeHighlights(for: talk.id)
        #expect(await eventually { office.library.meetings[0].notes?.actions.count == 1 })
        #expect(office.offers == 0 && office.tried.count == 3)
        #expect(office.library.meetings[0].title.isEmpty)
    }

    @Test func theFourthMeetingWithAINeedsPro() async {
        let office = office(talk)
        office.tried = [UUID(), UUID(), UUID()]
        office.desk.makeNotes(for: talk.id)
        office.desk.ask("When?", about: talk.id)
        #expect(office.offers == 2)
        #expect(office.desk.work.isEmpty)
        #expect((office.model as? FakeModel)?.requests.isEmpty == true)
        office.isPro = true
        office.desk.makeNotes(for: talk.id)
        #expect(await eventually { office.library.meetings[0].notes != nil })
        #expect(office.offers == 2)
    }

    @Test func aSuggestedTitleIsOnlyUsedWhenThereIsNone() async {
        var named = talk
        named = Meeting(title: "My title", started: tuesday, language: "en_US")
        named.segments = talk.segments
        let office = office(talk, named)
        office.model = FakeModel { _ in NotesDraft(title: "The plan", summary: ["Short."]) }
        office.desk.makeNotes(for: talk.id)
        office.desk.makeNotes(for: named.id)
        #expect(await eventually { office.library.meetings.allSatisfy { $0.notes != nil } })
        #expect(office.library[talk.id]?.title == "The plan")
        #expect(office.library[named.id]?.title == "My title")
        #expect(Set(office.tried) == [talk.id, named.id])
    }

    @Test func keepsCheckMarksWhenNotesAreMadeAgain() async {
        var done = talk
        done.notes = Notes(actions: [Todo(text: "Send the plan", isDone: true), Todo(text: "Book a room")], writer: .highlights, written: tuesday)
        let office = office(done)
        office.model = FakeModel { _ in NotesDraft(actions: [Todo(text: "Send the plan to them"), Todo(text: "Call the hotel")]) }
        office.desk.makeNotes(for: done.id)
        #expect(await eventually { office.library.meetings[0].notes?.writer == .appleIntelligence })
        #expect(office.library.meetings[0].notes?.actions.map(\.isDone) == [true, false])
    }

    @Test func keepsTheQuestionWhenTheAnswerFails() async {
        let office = office(talk)
        office.problem = ModelError.other("No connection")
        office.desk.ask(" Who sends it? ", about: talk.id)
        #expect(await eventually { office.desk.problems[talk.id] == .init(text: "No connection", question: "Who sends it?") })
        #expect(office.desk.work.isEmpty && office.tried.isEmpty)
        office.problem = nil
        office.model = FakeModel(reply: { _ in "You do [0:05]." })
        office.desk.ask("Who sends it?", about: talk.id)
        #expect(await eventually { office.library.meetings[0].answers.map(\.text) == ["You do."] })
        #expect(office.desk.problems.isEmpty && office.tried == [talk.id])
    }

    @Test func aCancelledRequestLeavesNothing() async {
        let office = office(talk), isCancelled = DispatchSemaphore(value: 0)
        let model = FakeModel { _ in
            isCancelled.wait()
            return NotesDraft(title: "Too late", summary: ["Too late."])
        }
        office.model = model
        office.desk.makeNotes(for: talk.id)
        #expect(await eventually { !model.requests.isEmpty })
        office.desk.cancel(talk.id)
        isCancelled.signal()
        #expect(office.desk.work.isEmpty)
        try? await Task.sleep(for: .milliseconds(100))
        #expect(office.library.meetings[0].notes == nil)
        #expect(office.desk.problems.isEmpty)
    }
}

@MainActor
struct FolderSyncTests {
    private let files = TemporaryFolder()
    private let target = TemporaryFolder()

    private func sync(_ library: Library, isAllowed: @escaping () -> Bool = { true }) -> FolderSync {
        let sync = FolderSync(library: library, delay: .milliseconds(20)) { isAllowed() ? target.url : nil }
        library.onChange = sync.meetingChanged
        return sync
    }

    @Test func followsEveryChange() async {
        let library = library(in: files), sync = sync(library)
        let talk = meeting("Kickoff", (.you, "Hello"))
        library.add(talk)
        #expect(await eventually { target.names == ["2026-03-03 Kickoff.md"] })
        library.update(talk.id) { $0.title = "Start" }
        #expect(await eventually { target.names == ["2026-03-03 Start.md"] })
        #expect(sync.problem == nil)
    }

    @Test func waitsForTheEndOfTheRecordingAndForTheLicense() async {
        let library = library(in: files)
        var isAllowed = false
        let sync = sync(library) { isAllowed }
        var running = meeting("Running", (.you, "Hello"))
        running.status = .recording
        library.add(running)
        library.add(meeting("Done", (.you, "Hello")))
        sync.flush()
        #expect(target.names.isEmpty)
        isAllowed = true
        sync.saveAll()
        #expect(target.names == ["2026-03-03 Done.md"])
    }

    @Test func savesTheLastChangeBeforeTheAppQuits() {
        let library = library(in: files), sync = sync(library)
        library.add(meeting("Late", (.you, "Hello")))
        sync.flush()
        #expect(target.names == ["2026-03-03 Late.md"])
    }

    @Test func saysWhenTheFolderIsGone() {
        let library = library(in: files), sync = sync(library)
        library.add(meeting("Late", (.you, "Hello")))
        try? FileManager.default.removeItem(at: target.url)
        sync.flush()
        #expect(sync.problem?.hasPrefix("A copy of Late could not be saved in MeetingLensTests-") == true)
    }
}
