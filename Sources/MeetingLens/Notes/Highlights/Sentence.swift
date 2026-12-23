import Foundation
import NaturalLanguage

/// One sentence of the transcript, ready for the rules.
struct Sentence: Equatable {
    let speaker: Speaker
    let start: TimeInterval
    let end: TimeInterval
    let text: String
    /// In lower case, without punctuation, and with short forms written out: "I'll" is "i will".
    let words: [String]

    init(speaker: Speaker, start: TimeInterval, end: TimeInterval, text: String) {
        self.speaker = speaker
        self.start = start
        self.end = end
        self.text = text
        words = Self.words(in: text)
    }

    var isQuestion: Bool { text.hasSuffix("?") || text.hasSuffix("？") }

    /// Long enough to say something, and short enough to be read at a glance.
    var isQuotable: Bool { (12...260).contains(text.count) }

    /// "I'll send it on Friday, okay?" only sounds like a question.
    var asksForConsentOnly: Bool {
        isQuestion && ["okay", "right", "alright", "yes"].contains(words.last ?? "") && words.count > 3
    }

    /// The sentence without "So," or "Yeah, okay," in front.
    var plainText: String {
        var rest = Substring(text)
        while let space = rest.firstIndex(of: " "), Self.openers.contains(rest[..<space].lowercased().filter(\.isLetter)) {
            rest = rest[space...].drop { $0 == " " }
        }
        return rest.prefix(1).uppercased() + rest.dropFirst()
    }

    /// Where a phrase begins. The phrase is written the way `words` are.
    func index(of phrase: String) -> Int? {
        let wanted = phrase.split(separator: " ")
        guard words.count >= wanted.count else { return nil }
        return (0...(words.count - wanted.count)).first { start in
            wanted.indices.allSatisfy { words[start + $0] == wanted[$0] }
        }
    }

    func contains(_ phrases: [String]) -> Bool { phrases.contains { index(of: $0) != nil } }

    func starts(with phrases: [String]) -> Bool { phrases.contains { index(of: $0) == 0 } }

    // MARK: Splitting

    static func sentences(in segments: [Segment]) -> [Sentence] {
        let tokenizer = NLTokenizer(unit: .sentence)
        return joined(segments).flatMap { segment in
            tokenizer.string = segment.text
            /// When a place in the text was reached, if everything was said at the same speed.
            func time(at index: String.Index) -> TimeInterval {
                let share = Double(segment.text.distance(from: segment.text.startIndex, to: index)) / Double(max(segment.text.count, 1))
                return segment.start + share * (segment.end - segment.start)
            }
            return tokenizer.tokens(for: segment.text.startIndex..<segment.text.endIndex).compactMap { range in
                let text = segment.text[range].trimmingCharacters(in: .whitespacesAndNewlines)
                return text.isEmpty ? nil : Sentence(speaker: segment.speaker, start: time(at: range.lowerBound), end: time(at: range.upperBound), text: text)
            }
        }
    }

    /// The transcriber sometimes cuts a sentence in two where the speaker took a breath. In some
    /// languages it writes no full stops at all, and a whole meeting must not become one sentence.
    private static func joined(_ segments: [Segment]) -> [Segment] {
        segments.reduce(into: []) { result, segment in
            if let last = result.last, last.speaker == segment.speaker, segment.start - last.end < 3, last.text.count < 300,
               let mark = last.text.last, !".?!…。？！".contains(mark) {
                result[result.count - 1] = Segment(speaker: last.speaker, start: last.start, end: segment.end, text: last.text + " " + segment.text)
            } else {
                result.append(segment)
            }
        }
    }

    private static let openers: Set = ["so", "and", "but", "okay", "ok", "yeah", "yes", "yep", "well", "um", "uh", "right", "alright", "then",
                                       "sure", "great", "good", "cool", "perfect", "fine", "oh", "actually", "anyway", "also", "now", "hmm"]

    private static let shortForms = [
        "let's": "let us", "can't": "can not", "cannot": "can not", "won't": "will not", "gonna": "going to", "gotta": "have to", "wanna": "want to",
        "ok": "okay", "it's": "it is", "that's": "that is", "he's": "he is", "she's": "she is", "what's": "what is", "who's": "who is",
        "there's": "there is", "here's": "here is", "how's": "how is", "where's": "where is", "everything's": "everything is",
    ]
    private static let endings = [("n't", " not"), ("'ll", " will"), ("'re", " are"), ("'ve", " have"), ("'m", " am"), ("'d", " would"), ("'s", "")]

    static func words(in text: String) -> [String] {
        text.lowercased().replacingOccurrences(of: "\u{2019}", with: "'")
            .split { !($0.isLetter || $0.isNumber || $0 == "'") }
            .flatMap { word -> [Substring] in
                if let long = shortForms[String(word)] { return long.split(separator: " ") }
                for (ending, long) in endings where word.hasSuffix(ending) {
                    return (word.dropLast(ending.count) + long).split(separator: " ")
                }
                return [word]
            }
            .map(String.init)
    }
}
