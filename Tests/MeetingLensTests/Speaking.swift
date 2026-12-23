import Foundation
@testable import MeetingLens

/// A phrase as the transcriber would hear it: every word takes 0.3 seconds.
func say(_ text: String, by speaker: Speaker, at start: TimeInterval, isFinal: Bool = true) -> Phrase {
    var time = start
    let words = text.split(separator: " ").enumerated().map { index, word in
        defer { time += 0.3 }
        return Word(text: (index == 0 ? "" : " ") + word, start: time, end: time + 0.28)
    }
    return Phrase(speaker: speaker, words: words, isFinal: isFinal)
}

/// Two parts of one phrase, the second one starting at its own time.
func join(_ first: Phrase, _ second: Phrase) -> Phrase {
    first.with(first.words + [Word(text: " ", start: first.end, end: first.end)] + second.words)
}
