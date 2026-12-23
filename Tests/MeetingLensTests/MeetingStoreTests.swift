import Foundation
import Testing
@testable import MeetingLens

struct MeetingStoreTests {
    private let folder = TemporaryFolder()
    private var store: MeetingStore { MeetingStore(folder: folder.url.appending(path: "Meetings"), trash: { _ in }) }

    private var full: Meeting {
        var full = meeting("Kickoff", (.you, "Hello"), (.others, "Hi there"))
        full.ownNotes = "Ask about the budget"
        full.notes = Notes(title: "Kickoff", summary: [Point(text: "A short talk.")], decisions: [Point(text: "Start in May", time: 5)],
                           actions: [Todo(text: "Send the plan", owner: "You", due: "Friday", time: 5, isDone: true)],
                           questions: [Point(text: "Who pays?")], writer: .service(model: "a-model", host: "example.com"), written: tuesday)
        full.answers = [Answer(question: "When?", text: "In May.", times: [5], writer: .appleIntelligence)]
        full.copy = FolderCopy(name: "Kickoff.md", digest: "abc")
        return full
    }

    @Test func givesBackWhatWasSaved() async throws {
        let name = MeetingStore.name(for: full)
        #expect(name.hasPrefix("2026-03-03 "))
        let saved = full
        try store.save(saved, as: name)
        #expect(try await store.load().meetings == [name: saved])
    }

    @Test func theFileCanBeReadByPeople() throws {
        try store.save(full, as: "a.json")
        let text = try folder.read("Meetings/a.json")
        #expect(text.contains("\"text\" : \"Hi there\""))
        #expect(text.contains("\"version\" : 1"))
        #expect(text.contains("\"status\" : \"finished\""))
    }

    @Test func aFolderThatDoesNotExistYetIsEmpty() async throws {
        let contents = try await store.load()
        #expect(contents.meetings.isEmpty && contents.unreadable.isEmpty)
    }

    @Test func leavesFilesAloneThatItCannotRead() async throws {
        try store.save(full, as: "good.json")
        try folder.write("{ not a meeting", to: "Meetings/damaged.json")
        let newer = try folder.read("Meetings/good.json").replacingOccurrences(of: "\"version\" : 1", with: "\"version\" : 99")
        try folder.write(newer, to: "Meetings/newer.json")
        try folder.write("a note", to: "Meetings/readme.txt")
        let contents = try await store.load()
        #expect(contents.meetings.keys.sorted() == ["good.json"])
        #expect(contents.unreadable.sorted() == ["damaged.json", "newer.json"])
        #expect(try folder.read("Meetings/damaged.json") == "{ not a meeting")
        #expect(try folder.read("Meetings/newer.json") == newer)
    }

    @Test func onlyTheOwnerCanOpenTheFolder() throws {
        try store.save(full, as: "a.json")
        let attributes = try FileManager.default.attributesOfItem(atPath: store.folder.path)
        #expect(attributes[.posixPermissions] as? Int == 0o700)
    }
}
