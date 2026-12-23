import Foundation

/// The transcript while it is being made: what is final, without echoes, and what still changes.
struct LiveTranscript: Equatable, Sendable {
    /// Final, in the order it was said.
    private(set) var segments: [Segment] = []
    private var entries: [Entry] = []
    private var drafts: [Speaker: Phrase] = [:]

    private struct Entry: Equatable {
        let phrase: Phrase
        /// Nil when all of it was an echo.
        var shown: Segment?
    }

    /// What each side is saying right now.
    var speaking: [Segment] {
        Speaker.allCases.compactMap { drafts[$0].flatMap(shown) }.sorted { $0.start < $1.start }
    }

    mutating func add(_ phrase: Phrase) {
        guard phrase.isFinal else {
            drafts[phrase.speaker] = phrase
            return
        }
        drafts[phrase.speaker] = nil
        guard phrase.hasWords else { return }
        let place = entries.lastIndex { $0.phrase.start <= phrase.start }.map { $0 + 1 } ?? 0
        entries.insert(Entry(phrase: phrase, shown: nil), at: place)
        // The two sides are written down separately, so an echo can arrive before the words it copies.
        for index in entries.indices where index == place || isEcho(entries[index].phrase, near: phrase) {
            entries[index].shown = shown(entries[index].phrase)
        }
        segments = entries.compactMap(\.shown)
    }

    /// Keeps the words that will never become final, because nobody is listening any more.
    mutating func settle() {
        for draft in drafts.values { add(Phrase(speaker: draft.speaker, words: draft.words, isFinal: true)) }
    }

    private func isEcho(_ mine: Phrase, near other: Phrase) -> Bool {
        mine.speaker == .you && other.speaker == .others && Self.isNear(mine, other)
    }

    private static func isNear(_ a: Phrase, _ b: Phrase) -> Bool {
        a.end > b.start - EchoFilter.reach && a.start < b.end + EchoFilter.reach
    }

    private func shown(_ phrase: Phrase) -> Segment? {
        guard phrase.speaker == .you else { return phrase.hasWords ? phrase.segment : nil }
        var others = Array(entries.lazy.map(\.phrase).filter { $0.speaker == .others && Self.isNear(phrase, $0) })
        if let draft = drafts[.others] { others.append(draft) }
        return EchoFilter.clean(phrase, others: others.flatMap(\.words)).flatMap { $0.hasWords ? $0.segment : nil }
    }
}
