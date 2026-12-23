import Foundation

/// Sound without gaps on its way to the speech engine. It waits here while the engine gets ready.
struct Stretch {
    /// Pieces that come a little early or late still follow each other.
    private static let tolerance: TimeInterval = 0.5
    /// How long to leave an engine alone that has failed.
    private static let retryPause: TimeInterval = 5

    /// Seconds since the meeting began.
    let start: TimeInterval
    let sound: AsyncStream<Sound>
    let input: AsyncStream<Sound>.Continuation
    private var end: TimeInterval
    private var isBroken = false
    private var converter = SoundConverter()

    init(start: TimeInterval) {
        self.start = start
        end = start
        (sound, input) = AsyncStream.makeStream()
    }

    /// Whether sound that begins at `time` belongs in here. It does not when something is missing in
    /// between, or when the engine gave up on this stretch a while ago.
    func goesOn(at time: TimeInterval) -> Bool {
        isBroken ? time - start < Self.retryPause : time - end <= Self.tolerance
    }

    mutating func add(_ piece: Sound) {
        end += piece.duration
        guard let piece = converter.convert(piece) else { return }
        if case .terminated = input.yield(piece) { isBroken = true }
    }
}
