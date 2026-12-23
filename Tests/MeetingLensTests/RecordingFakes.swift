import AVFAudio
import Foundation
import Synchronization
@testable import MeetingLens

/// Sound of a certain length and loudness. What it sounds like does not matter in these tests.
func sound(_ seconds: TimeInterval = 0.1, peak: Float = 0.1, at start: TimeInterval = 0) -> Sound {
    let format = AVAudioFormat(standardFormatWithSampleRate: 16_000, channels: 1)!
    let frames = AVAudioFrameCount((seconds * 16_000).rounded())
    let buffer = AVAudioPCMBuffer(pcmFormat: format, frameCapacity: frames)!
    buffer.frameLength = frames
    for index in 0..<Int(frames) { buffer.floatChannelData![0][index] = index.isMultiple(of: 2) ? peak : -peak }
    return Sound(buffer: buffer, start: start)
}

/// A clock that moves only when a test says so.
final class HandClock: Sendable {
    private let time = Mutex(1000.0)

    var now: TimeInterval { time.withLock { $0 } }
    func advance(_ seconds: TimeInterval) { time.withLock { $0 += seconds } }
    func meetingClock() -> MeetingClock { MeetingClock { self.now } }
}

/// A microphone, or the sound of the Mac, played by a test.
final class FakeSource: AudioSource {
    private let stream: AsyncStream<AudioEvent>
    private let input: AsyncStream<AudioEvent>.Continuation
    private let refusal: RecordingError?
    private let permission: AsyncStream<Void>?
    private let stopped = Atomic(false)

    /// `permission`: the source opens only once this stream ends, like a person answering a question.
    init(refusal: RecordingError? = nil, permission: AsyncStream<Void>? = nil) {
        (stream, input) = AsyncStream.makeStream()
        self.refusal = refusal
        self.permission = permission
    }

    var isStopped: Bool { stopped.load(ordering: .relaxed) }

    func start() async throws -> AsyncStream<AudioEvent> {
        if let permission { for await _ in permission {} }
        if let refusal { throw refusal }
        return stream
    }

    func stop() async {
        stopped.store(true, ordering: .relaxed)
        input.finish()
    }

    func play(_ piece: Sound) { input.yield(.sound(piece)) }
    func lose(_ reason: String) { input.yield(.lost(reason)) }
}

/// Hears one word of its script in every piece of sound, however long it is.
final class FakeEngine: SpeechEngine {
    enum Behavior { case normal, hangs, breaksOnce, offline }

    private let script: Mutex<[Speaker: [String]]>
    private let behavior: Behavior
    private let failures = Atomic(0)
    private let closed = Atomic(false)

    init(_ script: [Speaker: String], behavior: Behavior = .normal) {
        self.script = Mutex(script.mapValues { $0.split(separator: " ").map(String.init) })
        self.behavior = behavior
    }

    func prepare(report: @escaping @Sendable (SpeechReadiness) -> Void) {
        report(behavior == .offline ? .failed("No connection") : .ready)
    }

    var isClosed: Bool { closed.load(ordering: .relaxed) }

    func close() { closed.store(true, ordering: .relaxed) }

    func phrases(in sound: AsyncStream<Sound>, by speaker: Speaker) -> AsyncThrowingStream<Phrase, any Error> {
        AsyncThrowingStream { continuation in
            Task {
                var words: [Word] = []
                var time = 0.0
                for await piece in sound {
                    if behavior == .offline { continue }
                    if behavior == .breaksOnce, failures.add(1, ordering: .relaxed).oldValue == 0 {
                        return continuation.finish(throwing: CocoaError(.featureUnsupported))
                    }
                    let next = script.withLock { $0[speaker]?.isEmpty == false ? $0[speaker]?.removeFirst() : nil }
                    if let next {
                        words.append(Word(text: (words.isEmpty ? "" : " ") + next, start: time, end: time + piece.duration))
                        continuation.yield(Phrase(speaker: speaker, words: words, isFinal: false))
                    }
                    time += piece.duration
                }
                if behavior == .hangs || behavior == .offline { return }
                if !words.isEmpty { continuation.yield(Phrase(speaker: speaker, words: words, isFinal: true)) }
                continuation.finish()
            }
        }
    }
}

/// Waits until something becomes true. False when it never does.
@MainActor
func eventually(_ condition: () -> Bool) async -> Bool {
    for _ in 0..<500 {
        if condition() { return true }
        try? await Task.sleep(for: .milliseconds(5))
    }
    return condition()
}
