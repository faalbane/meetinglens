import Foundation
import Testing
@testable import MeetingLens

@MainActor
struct RecorderTests {
    /// A recorder with a hand-driven clock, and the sources it asked for.
    @MainActor private final class Studio {
        let time = HandClock()
        var sources: [(speaker: Speaker, source: FakeSource)] = []
        var make: (Speaker) -> FakeSource = { _ in FakeSource() }
        let engine: FakeEngine
        private(set) var recorder: Recorder!

        init(_ script: [Speaker: String] = [:], behavior: FakeEngine.Behavior = .normal, patience: Duration = .seconds(5)) {
            let engine = FakeEngine(script, behavior: behavior)
            self.engine = engine
            recorder = Recorder(patience: patience, clock: time.meetingClock, engine: { engine }) { [unowned self] speaker in
                let source = make(speaker)
                sources.append((speaker, source))
                return source
            }
        }

        func latest(_ speaker: Speaker) -> FakeSource { sources.last { $0.speaker == speaker }!.source }

        /// Time passes while one side makes a sound.
        func play(_ speaker: Speaker, _ seconds: TimeInterval = 0.5, peak: Float = 0.1) {
            latest(speaker).play(sound(seconds, peak: peak, at: time.now))
            time.advance(seconds)
        }
    }

    private func lines(_ recorder: Recorder) -> [String] {
        recorder.transcript.segments.map { "\($0.speaker.name): \($0.text)" }
    }

    @Test func writesDownBothSides() async {
        let studio = Studio([.others: "Can we start?", .you: "Yes, let us start."])
        await studio.recorder.start()
        #expect(studio.recorder.state == .recording)
        for _ in 0..<3 { studio.play(.others) }
        for _ in 0..<4 { studio.play(.you) }
        await studio.recorder.stop()
        #expect(studio.recorder.state == .idle)
        #expect(Set(lines(studio.recorder)) == ["Others: Can we start?", "You: Yes, let us start."])
        #expect(studio.sources.allSatisfy { $0.source.isStopped })
        #expect(studio.engine.isClosed)
    }

    @Test func soundThatIsThereAtOnceBelongsToTheBeginning() async {
        let studio = Studio([.others: "Hello", .you: "Hello"])
        studio.make = { [time = studio.time] _ in
            let source = FakeSource()
            source.play(sound(at: time.now))
            return source
        }
        await studio.recorder.start()
        await studio.recorder.stop()
        #expect(studio.recorder.transcript.segments.map(\.start) == [0])
    }

    @Test func showsLevelsAndWordsWhileRecording() async {
        let studio = Studio([.you: "Hello there"])
        await studio.recorder.start()
        studio.play(.you)
        #expect(await eventually { studio.recorder.transcript.speaking.first?.text == "Hello" })
        #expect(studio.recorder.levels[.you]?.peak == 0.1)
        #expect(studio.recorder.speech == .ready)
    }

    @Test func aRefusedMicrophoneStopsEverythingAndTheOthersCanStillBeRecorded() async {
        let studio = Studio([.others: "Hello"])
        studio.make = { $0 == .you ? FakeSource(refusal: .microphoneRefused) : FakeSource() }
        await studio.recorder.start()
        #expect(studio.recorder.state == .failed(.microphoneRefused))
        #expect(!studio.recorder.isBusy)
        #expect(studio.sources.map(\.speaker) == [.you])

        await studio.recorder.start([.others])
        #expect(studio.recorder.state == .recording)
        studio.play(.others)
        await studio.recorder.stop()
        #expect(lines(studio.recorder) == ["Others: Hello"])
    }

    @Test func goesOnWithoutTheOthersWhenTheMacCannotBeHeard() async {
        let studio = Studio()
        studio.make = { $0 == .others ? FakeSource(refusal: .cannotHearMac("error 1")) : FakeSource() }
        await studio.recorder.start()
        #expect(studio.recorder.state == .recording)
        #expect(studio.recorder.troubles[.others]?.contains("error 1") == true)
        #expect(studio.recorder.troubles[.you] == nil)
    }

    @Test func aPauseClosesTheSourcesAndDoesNotCount() async {
        let studio = Studio([.you: "One two three"])
        await studio.recorder.start()
        studio.play(.you)
        studio.recorder.pause()
        #expect(studio.recorder.state == .paused)
        #expect(await eventually { studio.sources.allSatisfy { $0.source.isStopped } })
        #expect(await eventually { studio.recorder.transcript.segments.map(\.text) == ["One"] })

        studio.time.advance(600)
        await studio.recorder.resume()
        #expect(studio.recorder.state == .recording)
        #expect(studio.sources.count == 4)
        studio.play(.you)
        await studio.recorder.stop()
        #expect(studio.recorder.transcript.segments.map(\.text) == ["One", "two"])
        #expect(studio.recorder.transcript.segments.map(\.start) == [0, 0.5])
        #expect(studio.recorder.clock.elapsed == 1)
    }

    @Test func staysPausedWhenTheMicrophoneIsGone() async {
        let studio = Studio()
        await studio.recorder.start()
        studio.recorder.pause()
        studio.make = { $0 == .you ? FakeSource(refusal: .noMicrophone) : FakeSource() }
        await studio.recorder.resume()
        #expect(studio.recorder.state == .paused)
        #expect(studio.recorder.troubles[.you] != nil)
    }

    @Test func stoppingDuringAPermissionQuestionClosesTheSourceLater() async {
        let studio = Studio()
        let (question, answer) = AsyncStream.makeStream(of: Void.self)
        studio.make = { _ in FakeSource(permission: question) }
        let starting = Task { await studio.recorder.start() }
        #expect(await eventually { studio.recorder.state == .preparing })
        await studio.recorder.stop()
        #expect(studio.recorder.state == .idle)
        answer.finish()
        await starting.value
        #expect(studio.recorder.state == .idle)
        #expect(studio.sources.count == 1)
        #expect(studio.latest(.you).isStopped)
    }

    @Test func startingTwiceRecordsOnce() async {
        let studio = Studio()
        await studio.recorder.start()
        await studio.recorder.start()
        #expect(studio.sources.count == 2)
    }

    @Test func givesUpOnAnEngineThatHangsButKeepsTheWords() async {
        let studio = Studio([.you: "Almost done"], behavior: .hangs, patience: .milliseconds(100))
        await studio.recorder.start()
        studio.play(.you)
        studio.play(.you)
        #expect(await eventually { studio.recorder.transcript.speaking.first?.text == "Almost done" })
        await studio.recorder.stop()
        #expect(studio.recorder.state == .idle)
        #expect(lines(studio.recorder) == ["You: Almost done"])
    }

    @Test func waitsForALanguageThatIsMissingUntilToldToStop() async {
        let studio = Studio([.you: "Hello"], behavior: .offline, patience: .milliseconds(20))
        await studio.recorder.start()
        #expect(await eventually { studio.recorder.speech == .failed("No connection") })
        #expect(studio.recorder.state == .recording)
        studio.play(.you)
        let stopping = Task { await studio.recorder.stop() }
        try? await Task.sleep(for: .milliseconds(200))
        #expect(studio.recorder.state == .finishing)
        studio.recorder.stopWaiting()
        await stopping.value
        #expect(studio.recorder.state == .idle)
    }

    @Test func anEngineErrorCostsAFewSecondsAtMost() async {
        let studio = Studio([.you: "Back again"], behavior: .breaksOnce)
        await studio.recorder.start([.you])
        studio.play(.you)
        #expect(await eventually { studio.recorder.speechTrouble != nil })
        for _ in 0..<12 { studio.play(.you) }
        await studio.recorder.stop()
        #expect(lines(studio.recorder) == ["You: Back again"])
        #expect(studio.recorder.speechTrouble == nil)
        #expect(studio.recorder.transcript.segments.map(\.start) == [5])
    }

    @Test func soundAfterAGapLandsAtItsOwnTime() async {
        let studio = Studio([.you: "Before after"])
        await studio.recorder.start([.you])
        studio.play(.you)
        studio.time.advance(9)
        studio.play(.you)
        await studio.recorder.stop()
        #expect(studio.recorder.transcript.segments.map(\.start) == [0, 9.5])
    }

    @Test func saysWhenASideIsLostAndWhenItIsBack() async {
        let studio = Studio()
        await studio.recorder.start()
        studio.latest(.you).lose("No microphone is connected.")
        #expect(await eventually { studio.recorder.troubles[.you] == "No microphone is connected." })
        studio.play(.you)
        #expect(await eventually { studio.recorder.troubles.isEmpty })
    }

    @Test func noticesThatTheOthersCannotBeHeard() async {
        let studio = Studio([.you: "Can anybody hear me?"])
        await studio.recorder.start()
        for _ in 0..<19 {
            studio.latest(.others).play(sound(1, peak: 0, at: studio.time.now))
            studio.play(.you, 1)
        }
        #expect(await eventually { studio.recorder.transcript.speaking.first?.text == "Can anybody hear me?" })
        #expect(!studio.recorder.cannotHearOthers)
        studio.play(.you, 2)
        #expect(await eventually { studio.recorder.cannotHearOthers })
        studio.play(.others, 0.5, peak: 0.01)
        #expect(await eventually { !studio.recorder.cannotHearOthers })
    }

    @Test func aMeetingInARoomNeedsNoWarning() async {
        let studio = Studio([.you: "Welcome everybody"])
        await studio.recorder.start()
        for _ in 0..<25 { studio.play(.you, 1) }
        #expect(await eventually { studio.recorder.cannotHearOthers })
        studio.recorder.stopWatchingForSilence()
        studio.play(.you, 1)
        await studio.recorder.stop()
        #expect(!studio.recorder.cannotHearOthers)
    }

    @Test func tellsWhenThereIsSomethingToSave() async {
        let studio = Studio([.you: "One two"])
        var saved: [Int] = []
        studio.recorder.onProgress = { [unowned studio] in saved.append(studio.recorder.transcript.segments.count) }
        await studio.recorder.start([.you])
        studio.play(.you)
        studio.time.advance(5)
        studio.play(.you)
        #expect(await eventually { saved == [1] })
        await studio.recorder.stop()
        #expect(saved == [1, 2, 2])
    }
}
