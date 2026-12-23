import Foundation
import Testing
@testable import MeetingLens

struct AccessTests {
    private let meetings = (0..<4).map { _ in UUID() }

    @Test func threeMeetingsAreFree() {
        var tried: [UUID] = []
        for meeting in meetings.prefix(3) {
            #expect(Access(isPro: false, tried: tried).allowsAI(for: meeting))
            tried.append(meeting)
        }
        let access = Access(isPro: false, tried: tried)
        #expect(access.freeMeetingsLeft == 0)
        #expect(!access.allowsAI(for: meetings[3]))
        // The ones that were started stay open, for more questions about them.
        #expect(meetings.prefix(3).allSatisfy(access.allowsAI))
        #expect(!access.allowsFolder)
    }

    @Test func proHasNoLimit() {
        let access = Access(isPro: true, tried: Array(meetings.prefix(3)))
        #expect(access.allowsAI(for: meetings[3]))
        #expect(access.allowsFolder)
    }

    #if !APPSTORE
    @Test func aWrongKeyChangesNothing() {
        let license = LicenseStore.demo
        #expect(!license.activate("NEXTUP-LENS-0000-0000-0000"))
        #expect(!license.isPro)
    }
    #endif
}

struct MeetingLinkTests {
    @Test(arguments: [
        ("meetinglens://meeting?title=Weekly%20planning", "Weekly planning"), ("meetinglens://meeting", ""), ("MeetingLens://Meeting?title=A", "A"),
        ("meetinglens://meeting?title=Two%0Alines%00here", "Two lines here"), ("meetinglens://meeting?start=1&title=%20%20B%20", "B"),
    ])
    func readsTheTitle(address: String, title: String) throws {
        #expect(MeetingLink(try #require(URL(string: address)))?.title == title)
    }

    @Test func keepsLongTitlesShort() throws {
        let link = MeetingLink(try #require(URL(string: "meetinglens://meeting?title=" + String(repeating: "x", count: 5000))))
        #expect(link?.title.count == 120)
    }

    @Test func ignoresOtherAddresses() throws {
        for address in ["meetinglens://start", "https://meeting?title=A", "meetinglens:meeting"] {
            #expect(MeetingLink(try #require(URL(string: address))) == nil)
        }
    }
}

@MainActor
struct AppSettingsTests {
    @Test func keepsAServiceThatVersionOneConnected() {
        let defaults = MemoryDefaults()
        #expect(AppSettings(defaults: defaults, standardMaker: .service).allowedHost == nil)
        defaults.set("https://example.com/v1", forKey: "serviceAddress")
        defaults.set("small", forKey: "serviceModel")
        #expect(AppSettings(defaults: defaults, standardMaker: .service).allowedHost == "example.com")
    }

    @Test func remembersEverything() {
        let defaults = MemoryDefaults()
        let first = AppSettings(defaults: defaults, standardMaker: .apple)
        #expect(first.maker == .apple && first.shortcut == nil && first.retention == .forever && first.showsMenuBarIcon && !first.makesNotesByItself)
        let meeting = UUID()
        first.maker = .service
        first.serviceAddress = "http://localhost:1234/v1"
        first.serviceModel = "small"
        first.allowedHost = "example.com"
        first.makesNotesByItself = true
        first.language = "de_DE"
        first.microphone = "mic-1"
        first.folder = URL(filePath: "/tmp/notes", directoryHint: .isDirectory)
        first.retention = .quarter
        first.showsMenuBarIcon = false
        first.hasSeenConsent = true
        first.triedMeetings = [meeting]
        let second = AppSettings(defaults: defaults, standardMaker: .highlights)
        #expect(second.maker == .service && second.serviceAddress == "http://localhost:1234/v1" && second.serviceModel == "small" && second.makesNotesByItself)
        #expect(second.language == "de_DE" && second.microphone == "mic-1" && second.folder?.path == "/tmp/notes" && second.retention == .quarter)
        #expect(second.allowedHost == "example.com")
        #expect(!second.showsMenuBarIcon && second.hasSeenConsent && !second.hasSeenWelcome && second.triedMeetings == [meeting])
        second.microphone = nil
        second.folder = nil
        let third = AppSettings(defaults: defaults, standardMaker: .highlights)
        #expect(third.microphone == nil && third.folder == nil)
    }

    @Test func theKeyIsNeverInTheSettings() {
        let defaults = MemoryDefaults()
        let settings = AppSettings(defaults: defaults, standardMaker: .service)
        let keys = KeysInMemory()
        keys.save("very-secret", for: "openrouter.ai")
        settings.serviceModel = "small"
        settings.allowedHost = "openrouter.ai"
        #expect(throws: Never.self) { try ModelChoice.model(for: "en_US", settings: settings, keys: keys) }
        #expect(!String(describing: defaults.dictionaryRepresentation()).contains("very-secret"))
    }

    @Test func explainsWhatIsMissing() {
        let settings = AppSettings(defaults: MemoryDefaults(), standardMaker: .highlights), keys = KeysInMemory()
        func problem() -> String? {
            do { _ = try ModelChoice.model(for: "en_US", settings: settings, keys: keys) } catch { return error.localizedDescription }
            return nil
        }
        #expect(problem()?.contains("Highlights are rules") == true)
        settings.maker = .service
        #expect(problem()?.contains("not set up yet") == true)
        settings.serviceModel = "small"
        #expect(problem() == "openrouter.ai needs a key. Enter it in Settings.")
        keys.save("key", for: "openrouter.ai")
        #expect(problem()?.contains("not allowed MeetingLens to send your meetings to openrouter.ai") == true)
        settings.allowedHost = "openrouter.ai"
        #expect(problem() == nil)
        settings.serviceAddress = "http://example.com/v1"
        #expect(problem()?.contains("https") == true)
        settings.serviceAddress = "http://localhost:11434/v1"
        #expect(problem() == nil)
    }
}
