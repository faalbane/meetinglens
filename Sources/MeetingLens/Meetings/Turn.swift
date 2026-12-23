import Foundation

/// What one side said before the other side spoke, in paragraphs that are pleasant to read.
struct Turn: Equatable, Identifiable, Sendable {
    let speaker: Speaker
    let start: TimeInterval
    private(set) var end: TimeInterval
    private(set) var text: String

    /// Both sides can begin at the same moment.
    struct ID: Hashable, Sendable {
        let speaker: Speaker
        let start: TimeInterval
    }

    var id: ID { ID(speaker: speaker, start: start) }

    /// A new paragraph starts after a pause this long, or when the last one has become long.
    private static let pause: TimeInterval = 6
    private static let longest = 420

    static func turns(in segments: [Segment]) -> [Turn] {
        segments.reduce(into: []) { turns, segment in
            guard let last = turns.last, last.speaker == segment.speaker,
                  segment.start - last.end < pause, last.text.count < longest else {
                turns.append(Turn(speaker: segment.speaker, start: segment.start, end: segment.end, text: segment.text))
                return
            }
            // Chinese and Japanese put no space between sentences.
            let separator = last.text.last.map(\.isIdeographicEnd) ?? true ? "" : " "
            turns[turns.count - 1].text += separator + segment.text
            turns[turns.count - 1].end = segment.end
        }
    }
}

private extension Character {
    var isIdeographicEnd: Bool { "。、！？".contains(self) }
}
