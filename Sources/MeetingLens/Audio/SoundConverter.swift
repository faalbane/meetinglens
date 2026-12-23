import AVFAudio

/// Turns sound of any format into the one that is wanted, piece by piece.
struct SoundConverter {
    /// What speech engines work with. A minute of it takes 2 MB, so it can wait in memory.
    static let speechFormat = AVAudioFormat(commonFormat: .pcmFormatInt16, sampleRate: 16_000, channels: 1, interleaved: true)!

    let format: AVAudioFormat
    private var converter: AVAudioConverter?

    init(to format: AVAudioFormat = speechFormat) {
        self.format = format
    }

    /// Nil when there is nothing to pass on yet.
    mutating func convert(_ sound: Sound) -> Sound? {
        let buffer = sound.buffer
        guard buffer.format != format else { return sound }
        if converter?.inputFormat != buffer.format {
            converter = AVAudioConverter(from: buffer.format, to: format)
            converter?.primeMethod = .none
            converter?.downmix = true
        }
        let slack = 64.0
        let frames = Double(buffer.frameLength) * format.sampleRate / buffer.format.sampleRate + slack
        guard let converter, let output = AVAudioPCMBuffer(pcmFormat: format, frameCapacity: AVAudioFrameCount(frames)) else {
            return nil
        }
        // The converter asks for input on this thread, before convert returns.
        nonisolated(unsafe) var input: AVAudioPCMBuffer? = buffer
        converter.convert(to: output, error: nil) { _, status in
            defer { input = nil }
            status.pointee = input == nil ? .noDataNow : .haveData
            return input
        }
        return output.frameLength > 0 ? Sound(buffer: output, start: sound.start) : nil
    }
}
