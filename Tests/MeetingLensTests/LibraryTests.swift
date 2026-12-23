import Foundation
import Synchronization
import Testing
@testable import MeetingLens

@MainActor
struct LibraryTests {
    private let folder = TemporaryFolder()

    private func library(delay: Duration = .milliseconds(10)) -> Library {
        let bin = folder.url.appending(path: "Bin")
        let store = MeetingStore(folder: folder.url.appending(path: "Meetings")) { file in
            try FileManager.default.createDirectory(at: bin, withIntermediateDirectories: true)
            try FileManager.default.moveItem(at: file, to: bin.appending(path: file.lastPathComponent))
        }
        return Library(store: store, delay: delay, retryPause: .milliseconds(50))
    }

    private var files: [String] { (try? FileManager.default.contentsOfDirectory(atPath: folder.url.appending(path: "Meetings").path)) ?? [] }
    private var bin: [String] { (try? FileManager.default.contentsOfDirectory(atPath: folder.url.appending(path: "Bin").path)) ?? [] }

    private func reloaded() async throws -> Library {
        let library = library()
        try await library.load()
        return library
    }

    @Test func savesByItself() async throws {
        let library = library()
        library.add(meeting("First"))
        #expect(files.isEmpty)
        #expect(await eventually { files.count == 1 })
        library.update(library.meetings[0].id) { $0.title = "Renamed" }
        #expect(await eventually { (try? folder.read("Meetings/\(files[0])").contains("Renamed")) ?? false })
        #expect(library.saveProblem == nil)
    }

    @Test func savesEverythingAtOnceWhenTheAppQuits() async throws {
        let library = library(delay: .seconds(60))
        library.add(meeting("One"))
        library.add(meeting("Two", at: tuesday + 60))
        #expect(library.flush())
        #expect(try await reloaded().meetings.map(\.title) == ["Two", "One"])
    }

    @Test func keepsTheNewestVersionWhenSavesOverlap() async throws {
        let library = library(delay: .milliseconds(1))
        library.add(meeting("Start"))
        for number in 0..<200 {
            library.update(library.meetings[0].id) { $0.ownNotes = "Version \(number)" }
            if number.isMultiple(of: 20) { try await Task.sleep(for: .milliseconds(2)) }
        }
        library.flush()
        #expect(try await reloaded().meetings.map(\.ownNotes) == ["Version 199"])
    }

    @Test func marksAMeetingThatWasCutOff() async throws {
        let library = library()
        var running = meeting("Running", (.you, "Hello"), (.others, "Hi"))
        running.status = .recording
        running.length = 1
        library.add(running)
        library.flush()
        let found = try await reloaded().meetings
        #expect(found.map(\.status) == [.cutOff])
        #expect(found.map(\.length) == [9])
        #expect(found.map(\.segments.count) == [2])
    }

    @Test func movesDeletedMeetingsToTheTrash() async throws {
        let library = library(delay: .seconds(60))
        library.add(meeting("Keep"))
        library.add(meeting("Delete", at: tuesday + 60))
        try library.delete([library.meetings[0].id])
        #expect(library.meetings.map(\.title) == ["Keep"])
        #expect(files.count == 1)
        #expect(bin.count == 1)
        #expect(try await reloaded().meetings.map(\.title) == ["Keep"])
    }

    @Test func saysWhenItCannotSaveAndTriesAgain() async throws {
        // A file where the folder should be.
        try folder.write("", to: "Meetings")
        let library = library()
        library.add(meeting("Important"))
        #expect(await eventually { library.saveProblem != nil })
        #expect(!library.flush())
        try FileManager.default.removeItem(at: folder.url.appending(path: "Meetings"))
        #expect(await eventually { library.saveProblem == nil && files.count == 1 })
    }

    @Test func listsWhatItCannotRead() async throws {
        let first = library()
        first.add(meeting("Good"))
        first.flush()
        try folder.write("?", to: "Meetings/bad.json")
        let second = try await reloaded()
        #expect(second.meetings.count == 1)
        #expect(second.unreadable.map(\.lastPathComponent) == ["bad.json"])
    }

    @Test func aCopyOfAFileDoesNotReplaceTheOriginal() async throws {
        let first = library()
        first.add(meeting("Good"))
        first.flush()
        try folder.write(folder.read("Meetings/\(files[0])").replacingOccurrences(of: "Good", with: "Copy"), to: "Meetings/zzz copy.json")
        #expect(try await reloaded().meetings.map(\.title) == ["Good"])
        #expect(files.count == 2)
    }

    @Test func reportsRealChangesOnly() {
        let library = library()
        var changes: [String] = []
        library.onChange = { old, new in changes.append("\(old?.title ?? "nothing") to \(new.title)") }
        library.add(meeting("A"))
        library.update(library.meetings[0].id) { $0.title = "A" }
        library.update(library.meetings[0].id) { $0.title = "B" }
        library.update(UUID()) { $0.title = "C" }
        #expect(changes == ["nothing to A", "A to B"])
    }
}
