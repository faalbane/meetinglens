import Foundation

/// Picks the sentences that say most about a meeting: the ones with the words that keep coming back.
struct KeySentences {
    private static let signals = [
        "the goal", "the main", "the biggest", "the problem", "the reason", "the plan is", "the idea is", "important", "priority", "in short", "to summarize",
        "the point is", "the key", "the risk", "deadline", "blocker", "the challenge", "what matters",
    ]

    private let topics: [Set<String>]
    private let weight: [String: Int]
    private let hints: Set<String>
    private let sentences: [Sentence]

    /// `hints`: what the person typed during the meeting. Sentences about it matter more.
    init(_ sentences: [Sentence], hints text: String) {
        self.sentences = sentences
        let finder = Topics()
        topics = sentences.map { finder.topics(in: $0.text) }
        weight = topics.joined().reduce(into: [:]) { $0[$1, default: 0] += 1 }
        hints = finder.topics(in: text)
    }

    func indices(besides used: Set<Int>) -> [Int] {
        let wanted = min(sentences.count / 8, 5)
        let ranked = sentences.indices.filter { !used.contains($0) && isTelling($0) }.map { ($0, score($0)) }
            .filter { $0.1 > 0 }.sorted { ($0.1, $1.0) > ($1.1, $0.0) }
        var chosen: [Int] = []
        for (index, _) in ranked where chosen.count < wanted {
            // Two sentences about the same thing are one too many.
            if chosen.allSatisfy({ topics[$0].intersection(topics[index]).count * 2 <= topics[index].count }) { chosen.append(index) }
        }
        return chosen.sorted()
    }

    private func isTelling(_ index: Int) -> Bool {
        let sentence = sentences[index]
        return !sentence.isQuestion && topics[index].count >= 2 && sentence.isQuotable
    }

    private func score(_ index: Int) -> Double {
        let topics = topics[index]
        let common = topics.reduce(0) { $0 + min((weight[$1] ?? 1) - 1, 6) }
        let bonus = (sentences[index].contains(Self.signals) ? 4 : 0) + 3 * topics.intersection(hints).count
        return Double(common + bonus) / Double(max(topics.count, 3)).squareRoot()
    }
}
