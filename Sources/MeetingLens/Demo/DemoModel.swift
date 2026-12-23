import Foundation

/// Writes notes and answers without a model: prepared ones for the invented meetings, quotes for the rest.
struct DemoModel: TextModel {
    let writer = Notes.Writer.appleIntelligence
    let capacity = 60_000

    func draft(_ request: ModelRequest) async throws -> NotesDraft {
        try await Task.sleep(for: .seconds(1.5))
        if let meeting = meeting(in: request), meeting.draft != NotesDraft() { return meeting.draft }
        return NotesDraft(title: DemoTalk.title, summary: ["The new version is out and runs well. Before Thursday, the help pages need pictures and the website needs the time of the demo."],
                          decisions: ["The demo is at ten in the morning and takes twenty minutes"],
                          actions: [Todo(text: "Add pictures to the help pages", owner: "Others", due: "Wednesday noon"), Todo(text: "Update the website with the time of the demo", owner: "You", due: "tonight"),
                                    Todo(text: "Ask the print shop if Wednesday works for the printed guides", owner: "You")],
                          questions: ["What would cards with a link cost?"])
    }

    /// A few words at a time, like a real one.
    func reply(_ request: ModelRequest, onText: @escaping @Sendable (String) -> Void) async throws -> String {
        let question = request.text.split(separator: "\n").last.map { String($0.replacing("Question: ", with: "")) } ?? ""
        let answer = meeting(in: request)?.replies[question] ?? quote(for: question, from: request.text)
        try await Task.sleep(for: .seconds(0.8))
        var written = ""
        for word in answer.split(separator: " ") {
            written += written.isEmpty ? word : " \(word)"
            onText(written)
            try await Task.sleep(for: .milliseconds(45))
        }
        return written
    }

    private func meeting(in request: ModelRequest) -> DemoMeeting? {
        DemoWeek.meetings.first { $0.segments.first.map { request.text.contains($0.text) } == true }
    }

    /// The line that has the most to do with the question.
    private func quote(for question: String, from text: String) -> String {
        let asked = Relevance.words(in: question)
        let lines = text.split(separator: "\n").filter { $0.hasPrefix("[") }.map(String.init)
        let scores = lines.map { Relevance.words(in: $0).intersection(asked).count }
        guard let best = scores.indices.max(by: { scores[$0] < scores[$1] }), scores[best] > 0,
              let line = lines[best].wholeMatch(of: /\[(?<time>[\d:]+)\] (?<speaker>\w+): (?<text>.*)/) else {
            return "Nobody talked about that in this meeting."
        }
        return "\(line.speaker == "You" ? "You" : "They") said: \u{201C}\(line.text)\u{201D} [\(line.time)]"
    }
}
