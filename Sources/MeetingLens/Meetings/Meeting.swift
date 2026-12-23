import Foundation

/// One meeting, as it is saved: a readable file that holds everything about it.
struct Meeting: Codable, Equatable, Identifiable, Sendable {
    static let fileVersion = 1

    enum Status: String, Codable, Sendable {
        case recording
        case finished
        /// The app or the Mac stopped before the recording did.
        case cutOff
    }

    var version = fileVersion
    let id: UUID
    var title: String
    let started: Date
    /// Seconds recorded, without pauses.
    var length: TimeInterval = 0
    /// The language that was spoken, such as `en_US`.
    var language: String
    var status = Status.recording
    /// What the person typed. The app never changes it.
    var ownNotes = ""
    var notes: Notes?
    var answers: [Answer] = []
    var segments: [Segment] = []
    /// The copy in the folder that every meeting is saved to, if there is one.
    var copy: FolderCopy?

    init(id: UUID = UUID(), title: String = "", started: Date, language: String) {
        self.id = id
        self.title = title
        self.started = started
        self.language = language
    }

    var hasWords: Bool { !segments.isEmpty }
    /// Nothing was said and nothing was typed.
    var isEmpty: Bool { segments.isEmpty && ownNotes.isBlank }

    /// What to call it where a name is needed.
    var displayTitle: String {
        title.isEmpty ? "Meeting at \(started.formatted(date: .omitted, time: .shortened))" : title
    }
}

enum Speaker: String, Codable, CaseIterable, Sendable {
    case you, others

    var name: String { self == .you ? "You" : "Others" }
}

/// Something one side said, in seconds since the meeting began.
struct Segment: Codable, Equatable, Sendable {
    let speaker: Speaker
    let start: TimeInterval
    let end: TimeInterval
    let text: String
}
