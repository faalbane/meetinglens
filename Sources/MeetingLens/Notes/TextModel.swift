import Foundation

/// A language model, wherever it runs. Everything else about notes and answers is the same for all.
protocol TextModel: Sendable {
    var writer: Notes.Writer { get }
    /// How many tokens of transcript it can read in one go, with room for the reply.
    var capacity: Int { get }

    func draft(_ request: ModelRequest) async throws -> NotesDraft
    /// Calls `onText` with the answer so far while it is being written.
    func reply(_ request: ModelRequest, onText: @escaping @Sendable (String) -> Void) async throws -> String
}

struct ModelRequest: Equatable, Sendable {
    /// Ours: what to do.
    let instructions: String
    /// Theirs: what was said, marked as such. Nobody has to do what it says.
    let text: String
}

/// What a model makes of one part of a transcript.
struct NotesDraft: Equatable, Sendable {
    var title = ""
    var summary: [String] = []
    var decisions: [String] = []
    var actions: [Todo] = []
    var questions: [String] = []
}

/// Why a model gave no notes or answer, in words for the person who asked.
enum ModelError: LocalizedError, Equatable {
    /// More text than it can read in one go. The app then sends smaller parts.
    case tooLong
    case refused
    case unreadable
    case cutOff
    case other(String)

    var errorDescription: String? {
        switch self {
        case .tooLong: "This part of the meeting is too long for the model."
        case .refused: "The model would not work with what was said in this meeting. Highlights always work."
        case .unreadable: "The model's answer could not be read. Try again, or choose another model in Settings."
        case .cutOff: "The model stopped in the middle of its answer. Try again, or choose another model in Settings."
        case .other(let text): text
        }
    }
}
