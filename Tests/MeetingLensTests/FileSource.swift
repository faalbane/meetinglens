import AVFAudio
import Foundation
import Synchronization
@testable import MeetingLens

/// Plays a recording to the app instead of a microphone, in real time or as fast as possible.
final class FileSource: AudioSource {
    private static let pieceLength = 0.1

    private let recording: Recording
    private let isRealTime: Bool
    private let playing = Mutex<Task<Void, Never>?>(nil)

    init(_ recording: Recording, isRealTime: Bool = false) {
        self.recording = recording
        self.isRealTime = isRealTime
    }

    func start() async throws -> AsyncStream<AudioEvent> {
        let (events, input) = AsyncStream.makeStream(of: AudioEvent.self)
        let begin = ProcessInfo.processInfo.systemUptime
        let pieces = recording.pieces(of: Self.pieceLength, from: begin)
        if isRealTime {
            let task = Task {
                for piece in pieces {
                    try? await Task.sleep(for: .seconds(piece.start + piece.duration - ProcessInfo.processInfo.systemUptime))
                    if Task.isCancelled { break }
                    input.yield(.sound(piece))
                }
                input.finish()
            }
            playing.withLock { $0 = task }
        } else {
            for piece in pieces { input.yield(.sound(piece)) }
            input.finish()
        }
        return events
    }

    func stop() async {
        playing.withLock { $0?.cancel() }
    }
}

/// Sound in memory, to be cut, mixed and played to the app.
struct Recording {
    static let format = AVAudioFormat(standardFormatWithSampleRate: 22_050, channels: 1)!
    private static var rate: Double { format.sampleRate }

    var samples: [Float]

    var duration: TimeInterval { Double(samples.count) / Self.rate }

    static func silence(_ seconds: TimeInterval) -> Recording {
        Recording(samples: [Float](repeating: 0, count: Int(seconds * rate)))
    }

    /// Spoken by this Mac into a file, without playing it.
    static func say(_ text: String, voice: String) throws -> Recording {
        let file = FileManager.default.temporaryDirectory.appending(path: "\(UUID().uuidString).aiff")
        defer { try? FileManager.default.removeItem(at: file) }
        let process = try Process.run(URL(filePath: "/usr/bin/say"), arguments: ["-v", voice, "-o", file.path, text])
        process.waitUntilExit()
        let audio = try AVAudioFile(forReading: file)
        let buffer = AVAudioPCMBuffer(pcmFormat: audio.processingFormat, frameCapacity: AVAudioFrameCount(audio.length))!
        try audio.read(into: buffer)
        var converter = SoundConverter(to: format)
        let sound = converter.convert(Sound(buffer: buffer, start: 0))!
        return Recording(samples: Array(UnsafeBufferPointer(start: sound.buffer.floatChannelData![0], count: Int(sound.buffer.frameLength))))
    }

    static func + (first: Recording, second: Recording) -> Recording { Recording(samples: first.samples + second.samples) }

    /// Both at the same time, the other one later and quieter: what a microphone hears of a loudspeaker.
    func mixed(with other: Recording, delay: TimeInterval, gain: Float) -> Recording {
        let offset = Int(delay * Self.rate)
        var mix = samples + [Float](repeating: 0, count: max(other.samples.count + offset - samples.count, 0))
        for (index, sample) in other.samples.enumerated() { mix[index + offset] += sample * gain }
        return Recording(samples: mix)
    }

    func pieces(of length: TimeInterval, from start: TimeInterval) -> [Sound] {
        let size = Int(length * Self.rate)
        return stride(from: 0, to: samples.count, by: size).map { first in
            let part = samples[first..<min(first + size, samples.count)]
            let buffer = AVAudioPCMBuffer(pcmFormat: Self.format, frameCapacity: AVAudioFrameCount(part.count))!
            buffer.frameLength = AVAudioFrameCount(part.count)
            for (index, sample) in part.enumerated() { buffer.floatChannelData![0][index] = sample }
            return Sound(buffer: buffer, start: start + Double(first) / Self.rate)
        }
    }
}
