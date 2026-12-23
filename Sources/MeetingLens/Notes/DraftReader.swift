import Foundation

/// Reads the notes out of a model's reply. Models wrap their JSON in all kinds of things, and small
/// ones leave parts out, so this takes what it can get.
enum DraftReader {
    static func draft(from reply: String) throws -> NotesDraft {
        let text = withoutThoughts(reply)
        guard let start = text.firstIndex(of: "{"), let end = text.lastIndex(of: "}"), start < end else {
            // No structure at all: better a plain summary than nothing.
            let paragraphs = text.split(separator: "\n").map(String.init).tidy
            guard !paragraphs.isEmpty, text.count > 40 else { throw ModelError.unreadable }
            return NotesDraft(summary: paragraphs)
        }
        guard let fields = try? JSONSerialization.jsonObject(with: Data(text[start...end].utf8)) as? [String: Any] else { throw ModelError.unreadable }
        let draft = NotesDraft(title: fields["title"] as? String ?? "", summary: texts(fields["summary"]), decisions: texts(fields["decisions"]),
                               actions: todos(fields["action_items"]), questions: texts(fields["open_questions"]))
        guard draft != NotesDraft() else { throw ModelError.unreadable }
        return draft
    }

    /// Some models think aloud before they answer.
    static func withoutThoughts(_ reply: String) -> String {
        guard let end = reply.range(of: "</think>", options: .backwards) else {
            return reply.contains("<think>") ? "" : reply
        }
        return String(reply[end.upperBound...])
    }

    private static func texts(_ value: Any?) -> [String] {
        switch value {
        case let text as String: text.components(separatedBy: "\n\n").tidy
        case let list as [Any]: list.compactMap { $0 as? String ?? ($0 as? [String: Any])?.values.compactMap { $0 as? String }.first }.tidy
        default: []
        }
    }

    private static func todos(_ value: Any?) -> [Todo] {
        (value as? [Any] ?? []).compactMap { item in
            if let text = item as? String { return Todo(task: text, owner: nil, due: nil) }
            guard let fields = item as? [String: Any], let task = fields["task"] as? String else { return nil }
            return Todo(task: task, owner: fields["owner"] as? String, due: fields["due"] as? String)
        }
    }
}

extension [String] {
    /// Without list marks and empty lines.
    var tidy: [String] {
        map { $0.trimmingCharacters(in: CharacterSet(charactersIn: " \t\n*-#•")) }.filter { !$0.isEmpty }
    }
}

extension Todo {
    /// Models like to write "not specified" instead of leaving a field empty.
    init?(task: String, owner: String?, due: String?) {
        guard let text = [task].tidy.first else { return nil }
        func said(_ text: String?) -> String? {
            guard let text = text?.trimmingCharacters(in: .whitespacesAndNewlines), !text.isEmpty else { return nil }
            let nothing = ["null", "none", "n/a", "unknown", "not", "unspecified", "tbd", "nil", "-"]
            return nothing.contains(text.lowercased().split(separator: " ").first.map(String.init) ?? "") ? nil : text
        }
        self.init(text: text, owner: said(owner), due: said(due))
    }
}
