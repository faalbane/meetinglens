import Accelerate
import AVFAudio

/// Collects the tiny buffers of a device into pieces of a tenth of a second, mixed down to one
/// channel. Used on one queue only.
final class PieceMaker: @unchecked Sendable {
    /// A jump in time that is more than an inaccurate clock.
    private static let jump: TimeInterval = 0.05

    private let format: AVAudioFormat?
    private let size: Int
    private let onPiece: (Sound) -> Void
    private var piece: AVAudioPCMBuffer?
    private var start: TimeInterval = 0

    init(rate: Double, onPiece: @escaping (Sound) -> Void) {
        format = AVAudioFormat(standardFormatWithSampleRate: rate, channels: 1)
        size = max(Int(rate / 10), 1)
        self.onPiece = onPiece
    }

    func add(_ list: UnsafePointer<AudioBufferList>, heardAt time: TimeInterval) {
        let buffers = UnsafeMutableAudioBufferListPointer(UnsafeMutablePointer(mutating: list))
        /// Where each channel begins, and how far apart its samples are.
        var channels: [(samples: UnsafePointer<Float>, step: Int)] = []
        var frames = Int.max
        for buffer in buffers {
            let count = Int(buffer.mNumberChannels)
            guard count > 0, let data = buffer.mData?.assumingMemoryBound(to: Float.self) else { continue }
            frames = min(frames, Int(buffer.mDataByteSize) / MemoryLayout<Float>.size / count)
            for channel in 0..<count { channels.append((UnsafePointer(data) + channel, count)) }
        }
        guard !channels.isEmpty, let format else { return }

        if let piece, abs(start + Double(piece.frameLength) / format.sampleRate - time) > Self.jump { finish() }
        var done = 0
        while done < frames {
            guard let piece = piece ?? AVAudioPCMBuffer(pcmFormat: format, frameCapacity: AVAudioFrameCount(size)), let output = piece.floatChannelData?[0] else { return }
            if self.piece == nil {
                self.piece = piece
                start = time + Double(done) / format.sampleRate
            }
            let filled = Int(piece.frameLength)
            let count = min(frames - done, size - filled)
            Self.mix(channels.map { ($0.samples + done * $0.step, $0.step) }, into: output + filled, count: count)
            piece.frameLength += AVAudioFrameCount(count)
            done += count
            if Int(piece.frameLength) == size { finish() }
        }
    }

    private func finish() {
        guard let piece else { return }
        onPiece(Sound(buffer: piece, start: start))
        self.piece = nil
    }

    private static func mix(_ channels: [(samples: UnsafePointer<Float>, step: Int)], into output: UnsafeMutablePointer<Float>, count: Int) {
        let length = vDSP_Length(count)
        vDSP_vclr(output, 1, length)
        for channel in channels { vDSP_vadd(output, 1, channel.samples, channel.step, output, 1, length) }
        var share = 1 / Float(channels.count)
        vDSP_vsmul(output, 1, &share, output, 1, length)
    }
}
