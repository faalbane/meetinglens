import Foundation

/// Notes by a language model. Long meetings are read in parts, and then the parts are put together.
struct ModelNotes: Sendable {
    /// How far along it is: parts done, and parts in all.
    typealias Progress = @Sendable (_ done: Int, _ all: Int) -> Void

    let model: any TextModel

    func notes(for meeting: Meeting, now: Date, progress: Progress = { _, _ in }) async throws -> Notes {
        let transcript = TranscriptText(meeting.segments)
        let ownNotes = String(meeting.ownNotes.prefix(model.capacity / 2))
        let parts = transcript.parts(of: model.capacity - TokenCount.estimate(ownNotes))
        var drafts: [NotesDraft] = []
        for (index, part) in parts.enumerated() {
            progress(index, parts.count)
            drafts += try await self.drafts(of: part, ownNotes: ownNotes)
        }
        progress(parts.count, parts.count)
        let whole = try await combine(drafts)
        return notes(from: whole, moments: Relevance(transcript), now: now)
    }

    /// Reads a part, in halves when it turns out to be too long after all.
    private func drafts(of part: TranscriptText, ownNotes: String) async throws -> [NotesDraft] {
        try Task.checkCancellation()
        do {
            let text = Prompts.transcript(part.text, ownNotes: ownNotes)
            return [try await model.draft(ModelRequest(instructions: Prompts.notes, text: text))]
        } catch ModelError.tooLong {
            let halves = part.parts(of: part.tokens / 2 + 1)
            guard halves.count > 1, part.tokens > 200 else { throw ModelError.tooLong }
            var drafts: [NotesDraft] = []
            for half in halves { drafts += try await self.drafts(of: half, ownNotes: ownNotes) }
            return drafts
        }
    }

    /// One draft out of many. The app keeps the lists itself, so that nothing gets lost, and the model
    /// writes the title and the summary.
    private func combine(_ drafts: [NotesDraft]) async throws -> NotesDraft {
        guard drafts.count > 1 else { return drafts.first ?? NotesDraft() }
        try Task.checkCancellation()
        let texts = drafts.map(Self.text)
        let groups = Self.groups(texts, capacity: model.capacity)
        if groups.count > 1 {
            var combined: [NotesDraft] = []
            for group in groups { combined.append(try await combine(Array(drafts[group]))) }
            return try await combine(combined)
        }
        var whole = NotesDraft()
        let marked = Prompts.marked(texts.enumerated().map { "Part \($0 + 1)\n\($1)" }.joined(separator: "\n\n"), as: "notes")
        do {
            whole = try await model.draft(ModelRequest(instructions: Prompts.combining, text: marked))
        } catch ModelError.tooLong {
            whole.title = drafts[0].title
            whole.summary = drafts.flatMap(\.summary)
            whole.questions = drafts.flatMap(\.questions)
        }
        let asked = drafts.flatMap(\.questions)
        whole.questions = Self.distinct(asked, by: { $0 }).filter { question in whole.questions.contains { Likeness.isSame($0, question) } }
        whole.decisions = Self.distinct(drafts.flatMap(\.decisions), by: { $0 })
        whole.actions = Self.distinct(drafts.flatMap(\.actions), by: \.text)
        return whole
    }

    /// Consecutive drafts that fit into one request together, never fewer than two.
    private static func groups(_ texts: [String], capacity: Int) -> [Range<Int>] {
        var groups: [Range<Int>] = []
        var size = 0
        for (index, text) in texts.enumerated() {
            let tokens = TokenCount.estimate(text) + 4
            if let last = groups.last, size + tokens <= capacity || last.count < 2 {
                groups[groups.count - 1] = last.lowerBound..<index + 1
                size += tokens
            } else {
                groups.append(index..<index + 1)
                size = tokens
            }
        }
        if groups.count > 1, let last = groups.last, last.count == 1 {
            groups.removeLast()
            groups[groups.count - 1] = groups[groups.count - 1].lowerBound..<last.upperBound
        }
        return groups
    }

    private static func text(of draft: NotesDraft) -> String {
        let questions = draft.questions.isEmpty ? [] : ["Open questions:"] + draft.questions.map { "- " + $0 }
        let decisions = draft.decisions.isEmpty ? [] : ["Decisions:"] + draft.decisions.map { "- " + $0 }
        return (draft.summary + decisions + questions).joined(separator: "\n")
    }

    private static func distinct<Item>(_ items: [Item], by text: (Item) -> String) -> [Item] {
        items.reduce(into: []) { kept, item in
            if !kept.contains(where: { Likeness.isSame(text($0), text(item)) }) { kept.append(item) }
        }
    }

    private func notes(from draft: NotesDraft, moments: Relevance, now: Date) -> Notes {
        func points(_ texts: [String]) -> [Point] { texts.map { Point(text: $0, time: moments.moment(of: $0)) } }
        var notes = Notes(writer: model.writer, written: now)
        notes.title = draft.title.isBlank ? nil : draft.title
        notes.summary = draft.summary.map { Point(text: $0) }
        notes.decisions = points(draft.decisions)
        notes.questions = points(draft.questions)
        notes.actions = draft.actions.map { action in
            var action = action
            action.time = moments.moment(of: action.text)
            return action
        }
        return notes
    }
}
