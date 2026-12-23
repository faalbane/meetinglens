import AVFAudio
import Foundation
import Synchronization

/// The conversation that is recorded in the demo. It goes on after a pause where it stopped.
final class DemoTalk: Sendable {
    static let title = "Launch check-in"
    static let ownNotes = "Keep the price simple\nAsk about the printed guides\nWho opens the booth?"

    private static let lines = DemoMeeting.segments(in: """
        others 0:01 Morning! Did the new version go out last night?
        you 0:04 Yes, around nine. No crashes so far, and the sign-ups look normal.
        others 0:09 Great. What is left before Thursday?
        you 0:12 Two things. The help pages still need pictures, and we have to decide on the price.
        others 0:19 I can do the pictures by Wednesday noon.
        you 0:22 Perfect. For the price, I would keep it simple. Forty-nine dollars, once.
        others 0:28 I like that. It is easy to explain, and nobody wants another subscription.
        you 0:34 Good, then we agreed on forty-nine. I will update the website tonight.
        others 0:39 One question. Do we have the printed guides for the event?
        you 0:43 Not yet. I will call the print shop after this and ask if Wednesday works.
        others 0:49 If it does not, we could hand out cards with a link instead.
        you 0:55 True, that would work too. Let me find out what cards would cost.
        others 1:00 And who is opening the booth on Thursday morning?
        you 1:04 I can be there at eight. Could you take over at noon?
        others 1:09 Noon is fine. I will bring lunch for everybody.
        you 1:13 Now that is what I call a plan.
        """)

    /// How much of the conversation each side has heard.
    private let heard = Mutex<[Speaker: TimeInterval]>([:])

    /// What this side says at a moment, up to that moment. Nil while it listens.
    func phrase(by speaker: Speaker, at time: TimeInterval) -> Phrase? {
        guard let line = Self.lines.first(where: { $0.speaker == speaker && $0.start <= time && time < $0.end + 0.3 }) else { return nil }
        let words = line.text.split(separator: " ")
        let pace = (line.end - line.start) / Double(words.count)
        let said = words.enumerated().map { index, word in
            Word(text: index == 0 ? String(word) : " \(word)", start: line.start + Double(index) * pace, end: line.start + Double(index + 1) * pace)
        }
        return Phrase(speaker: speaker, words: said.filter { $0.start <= time }, isFinal: time >= line.end)
    }

    func position(of speaker: Speaker) -> TimeInterval { heard.withLock { $0[speaker] ?? 0 } }

    func advance(_ speaker: Speaker, by seconds: TimeInterval) { heard.withLock { $0[speaker, default: 0] += seconds } }
}

/// Writes down the conversation as if it heard it.
struct DemoSpeech: SpeechEngine {
    let talk: DemoTalk

    func prepare(report: @escaping @Sendable (SpeechReadiness) -> Void) { report(.ready) }

    func phrases(in sound: AsyncStream<Sound>, by speaker: Speaker) -> AsyncThrowingStream<Phrase, any Error> {
        AsyncThrowingStream { output in
            let writing = Task {
                let begin = talk.position(of: speaker)
                var last: Phrase?
                for await piece in sound {
                    talk.advance(speaker, by: piece.duration)
                    guard let phrase = talk.phrase(by: speaker, at: talk.position(of: speaker)), phrase != last else { continue }
                    output.yield(phrase.moved(by: -begin))
                    last = phrase
                }
                output.finish()
            }
            output.onTermination = { _ in writing.cancel() }
        }
    }

    func close() {}
}

/// Sound that only moves the level meters.
final class DemoSource: AudioSource {
    private static let format = AVAudioFormat(standardFormatWithSampleRate: 16_000, channels: 1)!
    private static let pieceLength = 0.1

    private let speaker: Speaker
    private let talk: DemoTalk
    /// As if macOS did not let the app hear the other people.
    private let isRefused: Bool
    private let playing = Mutex<Task<Void, Never>?>(nil)

    init(_ speaker: Speaker, talk: DemoTalk, isRefused: Bool = false) {
        self.speaker = speaker
        self.talk = talk
        self.isRefused = isRefused
    }

    func start() async throws -> AsyncStream<AudioEvent> {
        let (events, output) = AsyncStream.makeStream(of: AudioEvent.self)
        if isRefused { output.yield(.refused) }
        let task = Task { [speaker, talk, isRefused] in
            var time = ProcessInfo.processInfo.systemUptime
            while !Task.isCancelled {
                let isSpeaking = !isRefused && talk.phrase(by: speaker, at: talk.position(of: speaker)) != nil
                output.yield(.sound(Self.sound(volume: isRefused ? 0 : isSpeaking ? .random(in: 0.03...0.3) : 0.001, at: time)))
                time += Self.pieceLength
                try? await Task.sleep(for: .seconds(max(time - ProcessInfo.processInfo.systemUptime, 0)))
            }
            output.finish()
        }
        playing.withLock { $0 = task }
        return events
    }

    func stop() async { playing.withLock { $0?.cancel() } }

    private static func sound(volume: Float, at time: TimeInterval) -> Sound {
        let count = AVAudioFrameCount(format.sampleRate * pieceLength)
        let buffer = AVAudioPCMBuffer(pcmFormat: format, frameCapacity: count)!
        buffer.frameLength = count
        for index in 0..<Int(count) { buffer.floatChannelData![0][index] = index.isMultiple(of: 2) ? volume : -volume }
        return Sound(buffer: buffer, start: time)
    }
}
