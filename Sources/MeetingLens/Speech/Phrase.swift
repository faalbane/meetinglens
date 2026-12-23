import Foundation

/// A word with the spaces around it, as the transcriber gave it, and when it was said.
struct Word: Equatable, Sendable {
    let text: String
    let start: TimeInterval
    let end: TimeInterval
}

/// What the transcriber heard in one go. It keeps changing until it is final.
struct Phrase: Equatable, Sendable {
    let speaker: Speaker
    let words: [Word]
    let isFinal: Bool

    var start: TimeInterval { words.first?.start ?? 0 }
    var end: TimeInterval { words.last?.end ?? 0 }
    var text: String { words.map(\.text).joined().trimmingCharacters(in: .whitespacesAndNewlines) }

    /// The transcriber sometimes hears noise as a row of dots.
    var hasWords: Bool { words.contains { $0.text.contains { $0.isLetter || $0.isNumber } } }

    var segment: Segment { Segment(speaker: speaker, start: start.inHundredths, end: end.inHundredths, text: text) }

    func with(_ words: some Sequence<Word>) -> Phrase {
        Phrase(speaker: speaker, words: Array(words), isFinal: isFinal)
    }

    func moved(by offset: TimeInterval) -> Phrase {
        with(words.map { Word(text: $0.text, start: $0.start + offset, end: $0.end + offset) })
    }
}

private extension TimeInterval {
    /// Finer than anyone needs, and short in the file.
    var inHundredths: TimeInterval { (self * 100).rounded() / 100 }
}
