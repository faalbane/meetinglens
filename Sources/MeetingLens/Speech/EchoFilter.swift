import Foundation

/// Without headphones the microphone hears the other people too, so their words turn up twice.
/// This takes the second copy out of what "You" said.
///
/// The wording alone cannot tell an echo from an answer: "March third works" says nearly the same as
/// "Does March third work for you?". The time can. An echo starts while the words are still being
/// said, and nobody repeats a sentence before its end.
enum EchoFilter {
    /// How long after a word its echo may come.
    static let reach: TimeInterval = 1
    /// Nobody can echo a word before it was said, but the times of the words are not exact.
    private static let tolerance: TimeInterval = 0.3
    /// Fewer matching words than this are chance, unless they are the whole phrase.
    private static let fewestWords = 3
    /// "is in the" turns up everywhere. One of the matching words has to say more than that: four
    /// letters, or two characters of Chinese or Japanese.
    private static let fewestBytes = 4
    /// A badly heard echo still matches in at least this share of its words.
    private static let leastShare = 0.5
    /// Badly heard words that may sit between two matching ones.
    private static let widestGap = 2
    /// The pause between two words of someone who is still speaking.
    private static let breath: TimeInterval = 0.25
    /// Next to an echo, fewer words than this are not taken for a sentence of my own.
    private static let shortestSentence = 5
    /// The share of letters that differ between a sentence of my own and what the others said
    /// meanwhile. Badly heard echoes stay below 0.55, sentences of my own start at 0.67.
    private static let leastDifference = 0.6

    /// `phrase` without the words that are an echo of `others`. Nil when nothing else is left.
    static func clean(_ phrase: Phrase, others: [Word]) -> Phrase? {
        let words = phrase.words
        let nearby = others.filter { $0.end > phrase.start - reach && $0.start < phrase.end + reach }
        guard !nearby.isEmpty else { return phrase }
        let matches = align(words, nearby)
        let echo = Set(runs(of: matches).filter { isCopy($0, of: words, others: nearby, matches: matches) }.joined())
        guard !echo.isEmpty else { return phrase }
        let originals = Set(echo.compactMap { matches[$0] })
        let unmatched = nearby.indices.filter { !originals.contains($0) }.map { nearby[$0] }
        // The rest is an echo too when it was mumbled while the others spoke.
        let own = words.indices.split { echo.contains($0) }.flatMap { rest in
            isSentence(words[rest], unlike: unmatched) ? Array(words[rest]) : words[rest].filter { !isCovered($0, by: nearby) }
        }
        let left = phrase.with(own)
        return left.hasWords ? left : nil
    }

    /// Whether a run of my words is a copy: enough of them match, and the copy began before the
    /// original had ended.
    private static func isCopy(_ run: ClosedRange<Int>, of mine: [Word], others: [Word], matches: [Int?]) -> Bool {
        let matched = run.compactMap { matches[$0] }
        guard let last = matched.last, Double(matched.count) >= Double(run.count) * leastShare else { return false }
        let isWhole = run.count >= mine.count - 1
        let saysMore = matched.contains { comparable(others[$0].text).utf8.count >= fewestBytes }
        guard matched.count >= fewestWords && saysMore || isWhole else { return false }
        return mine[run.lowerBound].start < others[last].end
    }

    /// Whether these words are something I said over the others, and not the others badly heard.
    private static func isSentence(_ mine: ArraySlice<Word>, unlike others: [Word]) -> Bool {
        guard mine.count >= shortestSentence, let first = mine.first, let last = mine.last else { return false }
        let meanwhile = others.filter { $0.end > first.start - reach && $0.start < last.end + tolerance }
        let letters = comparable(mine.map(\.text).joined())
        let changes = letters.distance(to: comparable(meanwhile.map(\.text).joined()), orPart: true)
        return Double(changes) > Double(letters.count) * leastDifference
    }

    /// Matching words with small gaps between them, as ranges of my words.
    private static func runs(of matches: [Int?]) -> [ClosedRange<Int>] {
        var runs: [ClosedRange<Int>] = []
        for index in matches.indices where matches[index] != nil {
            if let last = runs.last, index - last.upperBound <= widestGap + 1 {
                runs[runs.count - 1] = last.lowerBound...index
            } else {
                runs.append(index...index)
            }
        }
        return runs
    }

    private static func isCovered(_ word: Word, by others: [Word]) -> Bool {
        let middle = (word.start + word.end) / 2
        return others.contains { $0.start - breath <= middle && middle <= $0.end + breath }
    }

    /// For each of my words the matching word of the others, in order, close in time first.
    private static func align(_ mine: [Word], _ others: [Word]) -> [Int?] {
        let a = mine.map { comparable($0.text) }, b = others.map { comparable($0.text) }
        var best = Array(repeating: Array(repeating: 0.0, count: b.count + 1), count: a.count + 1)
        func gain(_ i: Int, _ j: Int) -> Double? {
            let lag = mine[i].start - others[j].start
            return lag > -tolerance && lag <= reach && alike(a[i], b[j]) ? 1 - abs(lag) / (reach * 2) : nil
        }
        for i in a.indices.reversed() {
            for j in b.indices.reversed() {
                best[i][j] = max(best[i + 1][j], best[i][j + 1], gain(i, j).map { $0 + best[i + 1][j + 1] } ?? 0)
            }
        }
        var matches = [Int?](repeating: nil, count: a.count)
        var i = 0, j = 0
        while i < a.count, j < b.count {
            if let gain = gain(i, j), best[i][j] == gain + best[i + 1][j + 1] {
                matches[i] = j
                i += 1
                j += 1
            } else if best[i][j] == best[i + 1][j] {
                i += 1
            } else {
                j += 1
            }
        }
        return matches
    }

    /// The same word, or one the transcriber may have heard differently.
    private static func alike(_ a: String, _ b: String) -> Bool {
        guard !a.isEmpty, !b.isEmpty else { return false }
        if a == b { return true }
        let length = min(a.count, b.count)
        guard length >= 4 else { return false }
        return a.distance(to: b) <= (length >= 8 ? 2 : 1)
    }

    private static func comparable(_ text: String) -> String {
        String(text.folding(options: [.caseInsensitive, .diacriticInsensitive, .widthInsensitive], locale: nil)
            .filter { $0.isLetter || $0.isNumber })
    }
}

private extension String {
    /// How many letters have to change to turn this into `other`, or into the part of it that fits best.
    func distance(to other: String, orPart: Bool = false) -> Int {
        let a = Array(self), b = Array(other)
        var row = orPart ? Array(repeating: 0, count: b.count + 1) : Array(0...b.count)
        for i in a.indices {
            var diagonal = row[0]
            row[0] = i + 1
            for j in b.indices {
                let next = a[i] == b[j] ? diagonal : 1 + Swift.min(diagonal, row[j], row[j + 1])
                diagonal = row[j + 1]
                row[j + 1] = next
            }
        }
        return orPart ? row.min()! : row[b.count]
    }
}
