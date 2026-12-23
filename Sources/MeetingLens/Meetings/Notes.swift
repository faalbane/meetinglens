import Foundation

/// What the app made of a transcript. The person's own notes are not in here: they are never changed.
struct Notes: Codable, Equatable, Sendable {
    /// A suggestion, used only when the person gave the meeting no title.
    var title: String?
    /// Short paragraphs. In highlights: the most telling sentences.
    var summary: [Point] = []
    var decisions: [Point] = []
    var actions: [Todo] = []
    /// Questions that nobody answered.
    var questions: [Point] = []
    /// Sentences with numbers and dates. Only highlights have these.
    var figures: [Point] = []
    var writer: Writer
    var written: Date

    /// Who wrote them.
    enum Writer: Codable, Equatable, Sendable {
        case highlights
        case appleIntelligence
        case service(model: String, host: String)
    }

    var isEmpty: Bool {
        summary.isEmpty && decisions.isEmpty && actions.isEmpty && questions.isEmpty && figures.isEmpty
    }
}

struct Point: Codable, Equatable, Sendable {
    var text: String
    /// When it was said, if it is a quote.
    var time: TimeInterval?
}

struct Todo: Codable, Equatable, Sendable {
    var text: String
    /// Only when it was said who does it, or by when.
    var owner: String?
    var due: String?
    var time: TimeInterval?
    var isDone = false
}

/// A question about a meeting and what the transcript says about it.
struct Answer: Codable, Equatable, Identifiable, Sendable {
    var id = UUID()
    let question: String
    let text: String
    /// The moments it is based on, in seconds since the meeting began.
    let times: [TimeInterval]
    let writer: Notes.Writer
}
