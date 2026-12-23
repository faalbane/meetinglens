import Foundation

/// A question about a meeting, answered from its transcript.
struct Question: Sendable {
    /// What people ask most, for those who do not know what to ask.
    static let suggestions = ["What did I promise?", "What is still open?", "Write a follow-up message"]

    let model: any TextModel

    func answer(_ question: String, about meeting: Meeting, onText: @escaping @Sendable (String) -> Void = { _ in }) async throws -> Answer {
        let transcript = TranscriptText(meeting.segments)
        let background = Self.background(of: meeting, limit: model.capacity / 4)
        var room = model.capacity - TokenCount.estimate(background) - TokenCount.estimate(question)
        while true {
            let lines = transcript.tokens <= room ? transcript : Relevance(transcript).lines(for: question, capacity: room)
            let text = [background, Prompts.marked(lines.text, as: "transcript"), "Question: \(question)"]
            let request = ModelRequest(instructions: Prompts.answer, text: text.filter { !$0.isEmpty }.joined(separator: "\n\n"))
            do {
                let reply = try await model.reply(request) { onText(CitedText($0, lines: lines.lines).text) }
                let cited = CitedText(reply, lines: lines.lines)
                guard !cited.text.isBlank else { throw ModelError.unreadable }
                return Answer(question: question, text: cited.text, times: cited.times, writer: model.writer)
            } catch ModelError.tooLong {
                room /= 2
                guard room > 100 else { throw ModelError.tooLong }
            }
        }
    }

    /// The notes and the last answer: they help with "What was it about?" and "And who does that?".
    private static func background(of meeting: Meeting, limit: Int) -> String {
        var parts: [String] = []
        if let notes = meeting.notes, notes.writer != .highlights {
            parts.append(Prompts.marked((notes.summary.map(\.text) + notes.decisions.map(\.text)).joined(separator: "\n"), as: "notes"))
        }
        if let last = meeting.answers.last {
            parts.append(Prompts.marked("\(last.question)\n\(last.text)", as: "previous-question"))
        }
        return parts.filter { TokenCount.estimate($0) < limit / parts.count }.joined(separator: "\n\n")
    }
}

/// An answer with the moments it names taken out of the text. Moments that are not in the transcript
/// are dropped: the model made them up.
struct CitedText: Equatable {
    let text: String
    let times: [TimeInterval]

    init(_ reply: String, lines: [TranscriptText.Line]) {
        // Every repetition has a limit, so that no reply can keep the app busy.
        let codes = /\s?[\[(]((?:\d{1,2}:)?\d{1,3}:\d{2}(?:\s?[,;-]\s?(?:\d{1,2}:)?\d{1,3}:\d{2}){0,20})[\])]/
        var times: [TimeInterval] = []
        for match in reply.matches(of: codes) {
            for code in match.1.split(whereSeparator: { ",;- ".contains($0) }) {
                guard let time = TimeInterval(timecode: code),
                      let line = lines.min(by: { abs($0.time - time) < abs($1.time - time) }), abs(line.time - time) < 3,
                      !times.contains(line.time) else { continue }
                times.append(line.time)
            }
        }
        self.times = times.sorted()
        text = reply.replacing(codes, with: "").trimmingCharacters(in: .whitespacesAndNewlines)
    }
}
