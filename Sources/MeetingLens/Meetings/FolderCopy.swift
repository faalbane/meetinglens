import CryptoKit
import Foundation

/// A copy of a meeting in a folder of the person's choice, for notes apps that read files.
/// Remembered in the meeting, so that a copy the person has changed is never overwritten.
struct FolderCopy: Codable, Equatable, Sendable {
    let name: String
    /// Of the text as it was written.
    let digest: String

    /// Writes or refreshes the copy and says where it is now.
    static func update(_ meeting: Meeting, in folder: URL) throws -> FolderCopy? {
        let text = Data(Export.text(of: meeting, as: .markdown).utf8)
        let old = meeting.copy
        if let old {
            // Gone or edited: from here on it belongs to the person.
            guard let current = try? Data(contentsOf: folder.appending(path: old.name)), digest(of: current) == old.digest else { return old }
            if digest(of: text) == old.digest { return old }
        }
        let stem = "\(meeting.started.fileDate) \(meeting.displayTitle.asFileName)"
        let name = freeName(stem, in: folder, besides: old?.name)
        try text.write(to: folder.appending(path: name), options: .atomic)
        if let old, old.name != name { try FileManager.default.removeItem(at: folder.appending(path: old.name)) }
        return FolderCopy(name: name, digest: digest(of: text))
    }

    private static func freeName(_ stem: String, in folder: URL, besides own: String?) -> String {
        for number in 1... {
            let name = number == 1 ? "\(stem).md" : "\(stem) \(number).md"
            if name == own || !FileManager.default.fileExists(atPath: folder.appending(path: name).path) { return name }
        }
        return "\(stem).md"
    }

    private static func digest(of data: Data) -> String {
        SHA256.hash(data: data).prefix(12).map { String(format: "%02x", $0) }.joined()
    }
}
