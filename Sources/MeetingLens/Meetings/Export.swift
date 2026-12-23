import Foundation

/// A meeting as text for other apps.
enum Export {
    enum Format: String, CaseIterable {
        case markdown, plainText

        var name: String { self == .markdown ? "Markdown" : "Plain text" }
        var fileExtension: String { self == .markdown ? "md" : "txt" }
    }

    struct Parts: OptionSet {
        let rawValue: Int
        static let notes = Parts(rawValue: 1), transcript = Parts(rawValue: 2)
        static let everything: Parts = [.notes, .transcript]
    }

    static func text(of meeting: Meeting, as format: Format, parts: Parts = .everything) -> String {
        var page = Page(format: format)
        page.title(meeting.displayTitle)
        page.paragraph(facts(about: meeting))
        if parts.contains(.notes) { add(notesOf: meeting, to: &page) }
        if parts.contains(.transcript), meeting.hasWords {
            page.heading("Transcript")
            for turn in Turn.turns(in: meeting.segments) {
                page.quote(turn.text, by: turn.speaker.name, at: turn.start.timecode)
            }
        }
        return page.text
    }

    private static func facts(about meeting: Meeting) -> String {
        let date = meeting.started.formatted(date: .complete, time: .shortened)
        let end = meeting.status == .cutOff ? ". The recording was cut off." : ""
        return "\(date), \(meeting.length.lengthText.lowercased())\(end)"
    }

    private static func add(notesOf meeting: Meeting, to page: inout Page) {
        if !meeting.ownNotes.isBlank {
            page.heading("My notes")
            page.paragraph(meeting.ownNotes.trimmingCharacters(in: .whitespacesAndNewlines))
        }
        if let notes = meeting.notes {
            add(notes.sections.prefix(notes.sectionsBeforeActions), to: &page)
            if !notes.actions.isEmpty {
                page.heading("Action items")
                page.tasks(notes.actions.map { ($0.fullText, $0.isDone) })
            }
            add(notes.sections.dropFirst(notes.sectionsBeforeActions), to: &page)
            page.remark(notes.writer.credit)
        }
        if !meeting.answers.isEmpty {
            page.heading("Questions and answers")
            for answer in meeting.answers {
                page.question(answer.question)
                page.paragraph(answer.text)
            }
        }
    }

    private static func add(_ sections: ArraySlice<Notes.Section>, to page: inout Page) {
        for section in sections {
            page.heading(section.title)
            section.isList ? page.list(section.points.map(\.text)) : section.points.forEach { page.paragraph($0.text) }
        }
    }
}

/// Text that grows from top to bottom.
private struct Page {
    let format: Export.Format
    private var blocks: [String] = []

    init(format: Export.Format) { self.format = format }

    var text: String { blocks.joined(separator: "\n\n") + "\n" }
    private var isMarkdown: Bool { format == .markdown }

    mutating func title(_ text: String) { blocks.append(isMarkdown ? "# \(text)" : text) }
    mutating func heading(_ text: String) { blocks.append(isMarkdown ? "## \(text)" : text.uppercased()) }
    mutating func question(_ text: String) { blocks.append(isMarkdown ? "**\(text)**" : text) }
    mutating func remark(_ text: String) { blocks.append(isMarkdown ? "*\(text)*" : text) }
    mutating func paragraph(_ text: String) { blocks.append(text) }
    mutating func list(_ items: [String]) { blocks.append(items.map { "- \($0)" }.joined(separator: "\n")) }

    mutating func tasks(_ items: [(text: String, isDone: Bool)]) {
        blocks.append(items.map { "- [\($0.isDone ? "x" : " ")] \($0.text)" }.joined(separator: "\n"))
    }

    mutating func quote(_ text: String, by speaker: String, at time: String) {
        blocks.append((isMarkdown ? "**\(speaker)** \(time)" : "\(speaker) (\(time))") + "\n" + text)
    }
}
