import Foundation

/// The folder with the meeting files. Each meeting is one readable file, named after its date.
struct MeetingStore: Sendable {
    static let standardFolder = URL.applicationSupportDirectory.appending(path: "MeetingLens/Meetings", directoryHint: .isDirectory)

    let folder: URL
    /// Puts a file where the person can get it back.
    var trash: @Sendable (URL) throws -> Void = { try FileManager.default.trashItem(at: $0, resultingItemURL: nil) }

    struct Contents: Sendable {
        /// By file name.
        var meetings: [String: Meeting] = [:]
        /// Damaged, or written by a newer version of the app. They are left alone.
        var unreadable: [String] = []
    }

    func load() async throws -> Contents {
        guard FileManager.default.fileExists(atPath: folder.path) else { return Contents() }
        let names = try FileManager.default.contentsOfDirectory(atPath: folder.path).filter { $0.hasSuffix(".json") }
        return await withTaskGroup(of: (String, Meeting?).self) { group in
            for name in names { group.addTask { (name, try? read(name)) } }
            return await group.reduce(into: Contents()) { contents, file in
                if let meeting = file.1 {
                    contents.meetings[file.0] = meeting
                } else {
                    contents.unreadable.append(file.0)
                }
            }
        }
    }

    func save(_ meeting: Meeting, as name: String) throws {
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true,
                                                attributes: [.posixPermissions: 0o700])
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys, .withoutEscapingSlashes]
        encoder.dateEncodingStrategy = .iso8601
        try encoder.encode(meeting).write(to: file(name), options: .atomic)
    }

    func delete(_ name: String) throws {
        try trash(file(name))
    }

    func file(_ name: String) -> URL { folder.appending(path: name, directoryHint: .notDirectory) }

    /// The name to give to the file of a new meeting. The date is the local one, as in the window.
    static func name(for meeting: Meeting) -> String {
        "\(meeting.started.fileDate) \(meeting.id.uuidString).json"
    }

    private func read(_ name: String) throws -> Meeting {
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        let meeting = try decoder.decode(Meeting.self, from: Data(contentsOf: file(name)))
        guard meeting.version <= Meeting.fileVersion else { throw CocoaError(.fileReadCorruptFile) }
        return meeting
    }
}

extension Date {
    /// `2026-12-23`, which sorts by day in every folder.
    var fileDate: String {
        formatted(Date.ISO8601FormatStyle(timeZone: .current).year().month().day())
    }
}
