import Foundation

/// Finds meetings by the words in them. Every word has to be somewhere in the meeting.
struct Search: Equatable, Sendable {
    struct Hit: Equatable, Sendable {
        let meeting: Meeting.ID
        /// A line that shows why it was found. Nil when the title says it all.
        let line: String?
    }

    private static let options: String.CompareOptions = [.caseInsensitive, .diacriticInsensitive, .widthInsensitive]
    private let words: [String]

    /// Nil when there is nothing to look for.
    init?(_ text: String) {
        words = text.split(whereSeparator: \.isWhitespace).map(String.init)
        if words.isEmpty { return nil }
    }

    func hits(in meetings: [Meeting]) -> [Hit] {
        meetings.compactMap(hit)
    }

    /// The places in a text that match, for marking them.
    func matches(in text: String) -> [Range<String.Index>] {
        words.flatMap { word in
            sequence(first: text.startIndex..<text.startIndex) { last in
                text.range(of: word, options: Self.options, range: last.upperBound..<text.endIndex)
            }.dropFirst()
        }
    }

    private func hit(_ meeting: Meeting) -> Hit? {
        var missing = words.filter { !contains(meeting.displayTitle, $0) }
        guard !missing.isEmpty else { return Hit(meeting: meeting.id, line: nil) }
        var best: String?
        for line in Self.lines(of: meeting) {
            let found = missing.filter { contains(line, $0) }
            guard !found.isEmpty else { continue }
            if best == nil { best = excerpt(of: line, around: found[0]) }
            missing.removeAll(where: found.contains)
            if missing.isEmpty { return Hit(meeting: meeting.id, line: best) }
        }
        return nil
    }

    private static func lines(of meeting: Meeting) -> some Sequence<String> {
        let notes = meeting.notes
        let written = [notes?.summary, notes?.decisions, notes?.questions, notes?.figures].flatMap { $0 ?? [] }.map(\.text)
            + (notes?.actions ?? []).map(\.text) + meeting.answers.flatMap { [$0.question, $0.text] }
        return meeting.ownNotes.split(whereSeparator: \.isNewline).map(String.init) + written + meeting.segments.lazy.map(\.text)
    }

    private func contains(_ text: String, _ word: String) -> Bool {
        text.range(of: word, options: Self.options) != nil
    }

    /// Long lines are cut so that the word can be seen in a narrow column.
    private func excerpt(of line: String, around word: String) -> String {
        guard let place = line.range(of: word, options: Self.options),
              let cut = line.index(place.lowerBound, offsetBy: -24, limitedBy: line.startIndex), cut > line.startIndex,
              let space = line[cut..<place.lowerBound].firstIndex(of: " ") else { return line }
        return "…" + line[line.index(after: space)...]
    }
}
