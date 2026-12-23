import Foundation
import NaturalLanguage

/// Finds the parts of a transcript that have to do with a question, by the words they share. Rare
/// words count for more, and the lines around a match come along, because answers follow questions.
struct Relevance {
    private let lines: [TranscriptText.Line]
    private let words: [Set<String>]
    /// In how many lines a word occurs.
    private let spread: [String: Int]

    init(_ transcript: TranscriptText) {
        lines = transcript.lines
        words = lines.map { Self.words(in: $0.text) }
        spread = words.joined().reduce(into: [:]) { $0[$1, default: 0] += 1 }
    }

    /// The best lines that fit, in the order they were said. Fills up with an even selection when only
    /// little matches, so that "What was it about?" gets an answer too.
    func lines(for question: String, capacity: Int) -> TranscriptText {
        let wanted = Self.words(in: question)
        let scores = words.map { line in line.intersection(wanted).reduce(0) { $0 + rarity($1) } }
        let ranked = scores.indices.filter { scores[$0] > 0 }.sorted { (scores[$0], $1) > (scores[$1], $0) }
        var chosen: Set<Int> = []
        var room = capacity
        func take(_ index: Int) {
            guard lines.indices.contains(index), !chosen.contains(index), lines[index].tokens <= room else { return }
            chosen.insert(index)
            room -= lines[index].tokens
        }
        for index in ranked.prefix(5) { [index, index + 1].forEach(take) }
        for index in ranked.prefix(5) { [index - 1, index + 2].forEach(take) }
        for index in ranked.dropFirst(5) { [index, index + 1].forEach(take) }
        let step = max(lines.count / 40, 1)
        for index in stride(from: 0, to: lines.count, by: step) { take(index) }
        return TranscriptText(lines: chosen.sorted().map { lines[$0] })
    }

    /// When something was said that sounds most like this text. Nil when nothing comes close.
    func moment(of text: String) -> TimeInterval? {
        let wanted = Self.words(in: text)
        guard wanted.count > 1 else { return nil }
        let all = wanted.reduce(0) { $0 + rarity($1) }
        let scores = words.map { line in line.intersection(wanted).reduce(0) { $0 + rarity($1) } }
        guard let best = scores.indices.max(by: { scores[$0] < scores[$1] }), scores[best] >= all * 0.4 else { return nil }
        return lines[best].time
    }

    private func rarity(_ word: String) -> Double {
        log(1 + Double(lines.count) / Double(spread[word] ?? 1))
    }

    /// Without endings such as the plural, and without the words that are in every sentence.
    static func words(in text: String) -> Set<String> {
        let tokenizer = NLTokenizer(unit: .word)
        tokenizer.string = text
        return Set(tokenizer.tokens(for: text.startIndex..<text.endIndex).compactMap { range in
            let word = text[range].folding(options: [.caseInsensitive, .diacriticInsensitive, .widthInsensitive], locale: nil)
            guard word.contains(where: { $0.isLetter || $0.isNumber }), !common.contains(word) else { return nil }
            let stem = endings.first { word.count > $0.count + 3 && word.hasSuffix($0) }
            return String(word.dropLast(stem?.count ?? 0))
        })
    }

    private static let endings = ["ing", "ed", "es", "s"]
    private static let common: Set = Set("""
        a an and are as at be been but by can could did do does for from get got had has have he her him his how i if in into is it its just
        me my no not of on or our she should so than that the their them then there they this to too up us was we were what when where which
        who why will with would you your others about any all some say said talk talked
        """.split(whereSeparator: \.isWhitespace).map(String.init))
}
