import Foundation
import Testing
@testable import MeetingLens

@MainActor
struct AppModelTests {
    private let folder = TemporaryFolder()
    private let time = HandClock()
    private let settings = AppSettings(defaults: MemoryDefaults(), standardMaker: .highlights)

    private func model(_ script: [Speaker: String] = [:], refusal: RecordingError? = nil, saved: [Meeting] = []) async throws -> AppModel {
        let store = MeetingStore(folder: folder.url, trash: { try FileManager.default.removeItem(at: $0) })
        for meeting in saved { try store.save(meeting, as: MeetingStore.name(for: meeting)) }
        let time = time
        let model = AppModel(.init(
            settings: settings,
            plan: Plan(unlock: .demo, settings: settings),
            keys: KeysInMemory(),
            store: store,
            recorder: Recorder(clock: time.meetingClock, engine: { FakeEngine(script) }) { speaker in
                let source = FakeSource(refusal: speaker == .you ? refusal : nil)
                source.play(sound(1, at: time.now))
                return source
            },
            model: { _ in FakeModel() },
            apple: { _ in .turnedOff },
            languages: { [SpeechLanguage(Locale(identifier: "de_DE"), isInstalled: true), SpeechLanguage(Locale(identifier: "en_US"), isInstalled: true)] },
            microphones: { [] }
        ))
        await model.load()
        return model
    }

    @Test func startsWithTheLanguageOfTheMac() async throws {
        #expect(try await model().settings.language == "de_DE")
        settings.language = "en_US"
        #expect(try await model().settings.language == "en_US")
        settings.language = "xx"
        #expect(try await model().settings.language == "de_DE")
    }

    @Test func recordsNothingBeforeThePersonHasReadAboutConsent() async throws {
        let model = try await model()
        var isShown = false
        model.showWindow = { isShown = true }
        model.startRecording()
        #expect(model.sheet == .consent && isShown)
        #expect(model.recorder.state == .idle)
        #expect(!model.settings.hasSeenConsent)
    }

    @Test func takesAlongWhatWasTypedBefore() async throws {
        settings.hasSeenConsent = true
        let model = try await model([.you: "Hello"])
        model.newMeeting(title: "Weekly")
        model.draft.notes = "Ask about May"
        model.startRecording()
        #expect(await eventually { model.session.meeting != nil })
        let meeting = try #require(model.library.meetings.first)
        #expect(meeting.title == "Weekly" && meeting.ownNotes == "Ask about May" && meeting.language == "de_DE")
        #expect(model.selection == meeting.id && model.shownMeeting == nil && model.draft == .init())
        time.advance(30)
        model.stopRecording()
        #expect(await eventually { model.session.meeting == nil && model.recorder.state == .idle })
        #expect(model.shownMeeting?.id == meeting.id && model.page == .transcript)
        #expect(model.library.meetings.first?.notes == nil)
    }

    @Test func aLinkGetsAMeetingReadyAndNeverRecords() async throws {
        settings.hasSeenConsent = true
        let model = try await model([.you: "Hello"])
        model.announceMeeting(title: "Weekly")
        #expect(model.isMeetingReady && model.draft.title == "Weekly" && model.selection == nil)
        #expect(model.recorder.state == .idle && model.sheet == nil)
        model.windowWasSeen()
        #expect(!model.isMeetingReady && model.draft.title == "Weekly")

        model.announceMeeting(title: "Monthly")
        model.startRecording()
        #expect(await eventually { model.session.meeting != nil })
        #expect(!model.isMeetingReady && model.library.meetings.first?.title == "Monthly")
        model.announceMeeting(title: "Another one")
        #expect(!model.isMeetingReady && model.draft == .init() && model.selection == model.session.meeting)
    }

    @Test func forgetsAnAnnouncedMeetingThatNobodyRecorded() async throws {
        let model = try await model()
        model.announceMeeting(title: "Weekly", for: .milliseconds(1))
        #expect(await eventually { !model.isMeetingReady && model.draft.title.isEmpty })
        model.announceMeeting(title: "Weekly", for: .milliseconds(1))
        model.draft.title = "Weekly with Kim"
        #expect(await eventually { !model.isMeetingReady })
        #expect(model.draft.title == "Weekly with Kim")
    }

    @Test func makesNotesByItselfWhenAsked() async throws {
        settings.hasSeenConsent = true
        settings.makesNotesByItself = true
        let model = try await model([.you: "I", .others: "Yes"])
        model.startRecording()
        #expect(await eventually { model.session.meeting != nil })
        model.stopRecording()
        #expect(await eventually { model.library.meetings.first?.notes?.writer == .highlights })
        #expect(model.page == .notes)
    }

    @Test func goesOnWithoutTheMicrophone() async throws {
        settings.hasSeenConsent = true
        let model = try await model([.others: "Hello"], refusal: .microphoneRefused)
        model.draft.title = "Weekly"
        model.startRecording()
        #expect(await eventually { model.recorder.state == .failed(.microphoneRefused) })
        #expect(model.library.meetings.isEmpty && model.draft.title == "Weekly")
        model.recorder.dismissFailure()
        model.startRecording([.others])
        #expect(await eventually { model.recorder.state == .recording })
        #expect(model.library.meetings.map(\.title) == ["Weekly"])
    }

    @Test func deletesOldMeetingsOnlyWhenAskedTo() async throws {
        let old = meeting("Old", at: .now.addingTimeInterval(-40 * 86_400), (.you, "Hi")), new = meeting("New", at: .now, (.you, "Hi"))
        var model = try await model(saved: [old, new])
        #expect(model.library.meetings.count == 2)
        model.selection = old.id
        model.keepMeetings(.month)
        #expect(model.library.meetings.map(\.title) == ["New"] && model.selection == nil)
        #expect(folder.names.count == 1)
        model = try await self.model(saved: [old])
        #expect(model.library.meetings.map(\.title) == ["New"])
    }

    @Test func savesEverythingBeforeQuitting() async throws {
        let model = try await model()
        model.library.add(meeting("Late", (.you, "Hi")))
        #expect(folder.names.isEmpty)
        #expect(model.saveBeforeQuitting())
        #expect(folder.names.count == 1)
    }
}

@MainActor
struct ServiceSetupTests {
    private let settings = AppSettings(defaults: MemoryDefaults(), standardMaker: .service)
    private let keys = KeysInMemory()

    @Test func connectsAndRemembersTheKey() async throws {
        let server = try await TestServer(.init(body: #"{"data": [{"id": "large"}, {"id": "small"}]}"#))
        let setup = ServiceSetup(settings: settings, keys: keys)
        setup.address = server.address
        setup.key = " test-key\n"
        await setup.connect()
        #expect(setup.connection == .models(["large", "small"]))
        #expect(settings.serviceAddress == server.address && settings.serviceModel == "large")
        #expect(server.requests.count == 1 && server.requests[0].hasPrefix("GET /v1/models HTTP/1.1") && server.requests[0].contains("Bearer test-key\r\n"))
        let again = ServiceSetup(settings: settings, keys: keys)
        #expect(again.key == "test-key" && again.address == server.address)
    }

    @Test func keepsTheChosenModel() async throws {
        let server = try await TestServer(.init(body: #"{"data": [{"id": "large"}, {"id": "small"}]}"#))
        settings.serviceAddress = server.address
        settings.serviceModel = "small"
        let setup = ServiceSetup(settings: settings, keys: keys)
        await setup.connect()
        #expect(settings.serviceModel == "small")
    }

    @Test func asksBeforeAnyTextCanGoToAService() async {
        let setup = ServiceSetup(settings: settings, keys: keys)
        setup.key = "secret"
        await setup.connect()
        #expect(setup.isAsking && setup.connection == .none && settings.allowedHost == nil)
        #expect(keys.key(for: "openrouter.ai").isEmpty)
    }

    @Test func disconnectingForgetsThePermissionAndTheKey() {
        keys.save("secret", for: "openrouter.ai")
        settings.allowedHost = "openrouter.ai"
        settings.serviceModel = "small"
        let setup = ServiceSetup(settings: settings, keys: keys)
        setup.disconnect()
        #expect(setup.key.isEmpty && keys.key(for: "openrouter.ai").isEmpty)
        #expect(settings.allowedHost == nil && settings.serviceModel.isEmpty && setup.connection == .none)
    }

    @Test func neverSendsAKeyToAnotherHost() {
        keys.save("secret", for: "openrouter.ai")
        let setup = ServiceSetup(settings: settings, keys: keys)
        #expect(setup.preset == .openRouter && setup.key == "secret")
        setup.preset = .ollama
        #expect(setup.key.isEmpty && settings.serviceModel.isEmpty)
        setup.preset = .openRouter
        #expect(setup.key == "secret")
    }

    @Test func saysWhatIsWrong() async {
        let setup = ServiceSetup(settings: settings, keys: keys)
        setup.address = "http://example.com/v1"
        #expect(setup.host == nil)
        await setup.connect()
        guard case .failed(let reason) = setup.connection else { return #expect(Bool(false), "should have failed") }
        #expect(reason.contains("https"))
        #expect(settings.serviceAddress == ServicePreset.openRouter.address)
    }
}

struct SafeLinksTests {
    private func links(_ text: String) -> [String] {
        SafeLinks.text(text).runs.compactMap { $0.link?.absoluteString }
    }

    @Test func opensOnlySafeAddresses() {
        #expect(links("See https://example.com/plan?a=1. Thanks") == ["https://example.com/plan?a=1"])
        #expect(links("(https://example.com/a) and https://example.org!") == ["https://example.com/a", "https://example.org"])
        #expect(links("http://example.com file:///etc/passwd javascript:alert(1) meetinglens://meeting ftp://example.com").isEmpty)
        #expect(links("https://bank.com@example.com/login").isEmpty)
    }

    @Test func changesNoText() {
        let text = "[Click](http://example.com) **bold** https://example.com"
        #expect(String(SafeLinks.text(text).characters) == text)
    }
}
