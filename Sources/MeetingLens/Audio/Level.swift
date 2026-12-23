import Accelerate
import AVFAudio

/// How loud a piece of sound is.
struct Level: Equatable, Sendable {
    /// The highest sample, from 0 to 1. Exactly 0 only when there was no sound at all.
    let peak: Float
    /// From 0 (quiet) to 1 (loud), in steps that match what people hear.
    let loudness: Float

    static let silence = Level(peak: 0, loudness: 0)

    private init(peak: Float, loudness: Float) {
        self.peak = peak
        self.loudness = loudness
    }

    init(_ sound: Sound) {
        guard let samples = sound.buffer.floatChannelData?[0], sound.buffer.frameLength > 0 else {
            self = .silence
            return
        }
        let count = vDSP_Length(sound.buffer.frameLength)
        var peak: Float = 0
        var average: Float = 0
        vDSP_maxmgv(samples, 1, &peak, count)
        vDSP_rmsqv(samples, 1, &average, count)
        let quietest: Float = -50
        let decibels = 20 * log10(max(average, 1e-7))
        self.init(peak: peak, loudness: min(max((decibels - quietest) / -quietest, 0), 1))
    }
}
