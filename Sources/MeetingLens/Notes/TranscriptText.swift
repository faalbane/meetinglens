import Foundation

/// The transcript as models get it: one line for each turn, with its time.
struct TranscriptText {
    struct Line: Equatable, Sendable {
        let time: TimeInterval
        let text: String
        let tokens: Int

        init(time: TimeInterval, text: String) {
            self.time = time
            self.text = text
            tokens = TokenCount.estimate(text) + 1
        }
    }

    let lines: [Line]

    init(_ segments: [Segment]) {
        lines = Turn.turns(in: segments).map { turn in
            Line(time: turn.start, text: "[\(turn.start.timecode)] \(turn.speaker.name): \(turn.text)")
        }
    }

    init(lines: [Line]) { self.lines = lines }

    var tokens: Int { lines.reduce(0) { $0 + $1.tokens } }
    var text: String { lines.map(\.text).joined(separator: "\n") }

    /// Consecutive parts that each fit. A part begins with the last line of the one before, so that an
    /// answer is not cut off from its question.
    func parts(of capacity: Int) -> [TranscriptText] {
        var parts: [[Line]] = []
        var part: [Line] = []
        var size = 0
        for line in lines.flatMap({ $0.split(to: capacity) }) {
            if size + line.tokens > capacity, let last = part.last {
                parts.append(part)
                let repeated = last.tokens < capacity / 8 && last.tokens + line.tokens <= capacity ? [last] : []
                part = repeated
                size = repeated.reduce(0) { $0 + $1.tokens }
            }
            part.append(line)
            size += line.tokens
        }
        if !part.isEmpty { parts.append(part) }
        return parts.map(TranscriptText.init(lines:))
    }
}

private extension TranscriptText.Line {
    func split(to capacity: Int) -> [TranscriptText.Line] {
        guard tokens > capacity else { return [self] }
        // Two characters for each token is on the safe side in every alphabet but the ones with one.
        let longest = max(TokenCount.estimate(text) > text.count / 2 ? capacity : capacity * 2, 1)
        var rest = Substring(text)
        var pieces: [TranscriptText.Line] = []
        while !rest.isEmpty {
            var piece = rest.prefix(longest)
            if piece.endIndex < rest.endIndex, let space = piece.lastIndex(of: " "), space > piece.startIndex { piece = piece[...space] }
            pieces.append(TranscriptText.Line(time: time, text: piece.trimmingCharacters(in: .whitespaces)))
            rest = rest[piece.endIndex...]
        }
        return pieces
    }
}
