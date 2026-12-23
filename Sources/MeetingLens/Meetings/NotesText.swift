import Foundation

/// How notes are laid out, the same in the window and in every export.
extension Notes {
    struct Section: Equatable {
        let title: String
        let symbol: String
        let points: [Point]
        let isList: Bool
    }

    /// Everything but the action items, which have check boxes. They come after the summary.
    var sections: [Section] {
        let isRules = writer == .highlights
        return [
            Section(title: isRules ? "Key sentences" : "Summary", symbol: "text.alignleft", points: summary, isList: isRules),
            Section(title: "Decisions", symbol: "checkmark.seal", points: decisions, isList: true),
            Section(title: "Open questions", symbol: "questionmark.circle", points: questions, isList: true),
            Section(title: "Numbers and dates", symbol: "number", points: figures, isList: true),
        ].filter { !$0.points.isEmpty }
    }

    /// How many sections come before the action items.
    var sectionsBeforeActions: Int { summary.isEmpty ? 0 : 1 }
}

extension Notes.Writer {
    /// Said under every set of notes, so that nobody takes them for more than they are.
    var credit: String {
        switch self {
        case .highlights: "Highlights picked by simple rules, not by AI. They quote what was said."
        case .appleIntelligence: "Written by Apple Intelligence on this Mac. It can make mistakes."
        case .service(let model, let host): "Written by \(model) at \(host). It can make mistakes."
        }
    }
}

extension Todo {
    /// `Send the contract (You, by Friday)`
    var fullText: String {
        let details = [owner, due].compactMap { $0 }.joined(separator: ", ")
        return details.isEmpty ? text : "\(text) (\(details))"
    }
}

extension String {
    var isBlank: Bool { allSatisfy(\.isWhitespace) }

    /// The text as the name of a file that every disk accepts. The name never starts with a dot.
    var asFileName: String {
        let parts = split { "/:\\*?\"<>|".contains($0) || $0.isNewline || $0.unicodeScalars.contains { $0.properties.generalCategory == .control } }
        let name = parts.joined(separator: " ").split(separator: " ").joined(separator: " ").drop { $0 == "." || $0 == " " }
        return name.isEmpty ? "Meeting" : String(name.prefix(80)).trimmingCharacters(in: .whitespaces)
    }
}
