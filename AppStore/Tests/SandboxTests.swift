import Foundation
import Testing
@testable import MeetingLens

/// What the app does outside its own memory, tried from inside the sandbox.
@MainActor
struct SandboxTests {
    @Test func runsInTheSandbox() {
        #expect(NSHomeDirectory().hasSuffix("/Library/Containers/\(Bundle.main.bundleIdentifier ?? "")/Data"))
        // Xcode lets apps under test read everything, but not write.
        #expect(throws: (any Error).self) { try Data().write(to: URL(filePath: "/Users/\(NSUserName())/not-allowed.txt")) }
    }

    @Test func keepsMeetingsAndPutsThemInTheTrash() async throws {
        let store = MeetingStore(folder: MeetingStore.standardFolder)
        let meeting = meeting("Sandbox", (.you, "Hello")), name = MeetingStore.name(for: meeting)
        try store.save(meeting, as: name)
        #expect(try await store.load().meetings[name]?.title == "Sandbox")
        var trashed: NSURL?
        try FileManager.default.trashItem(at: store.file(name), resultingItemURL: &trashed)
        let place = try #require(trashed?.path)
        #expect(place.hasPrefix("/Users/\(NSUserName())/.Trash/"), "It went to \(place)")
        #expect(try await store.load().meetings[name] == nil)
    }

    @Test func remembersAFolder() throws {
        let folder = TemporaryFolder(), defaults = MemoryDefaults()
        ChosenFolder.save(folder.url, in: defaults)
        #expect(defaults.data(forKey: "folderBookmark") != nil)
        let again = try #require(ChosenFolder.load(from: defaults))
        #expect(again.standardizedFileURL.resolvingSymlinksInPath().path == folder.url.standardizedFileURL.resolvingSymlinksInPath().path)
        try Data("Hello".utf8).write(to: again.appending(path: "note.md"), options: .atomic)
        #expect(folder.names == ["note.md"])
        ChosenFolder.save(nil, in: defaults)
        #expect(ChosenFolder.load(from: defaults) == nil)
    }

    @Test func keepsTheKeyInTheKeychain() throws {
        let keychain = Keychain(), host = "sandbox-test.invalid"
        try keychain.save("secret", for: host)
        #expect(keychain.key(for: host) == "secret")
        try keychain.save("other", for: host)
        #expect(keychain.key(for: host) == "other")
        try keychain.save("", for: host)
        #expect(keychain.key(for: host).isEmpty)
    }

    @Test func mayOpenAtLogin() throws {
        try LaunchAtLogin.set(true)
        #expect(LaunchAtLogin.state != .off)
        try LaunchAtLogin.set(false)
    }
}
