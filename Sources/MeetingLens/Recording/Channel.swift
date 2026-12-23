import Foundation

/// Carries the sound of one side to the speech engine, and the words back.
struct Channel: Sendable {
    enum Event: Sendable {
        case level(Speaker, Level)
        case phrase(Phrase)
        /// The source hears nothing for now.
        case lost(Speaker, String)
        /// The source is probably not allowed to hear anything.
        case refused(Speaker)
        /// The speech engine stopped with an error. It gets another chance soon.
        case stuck(String)
    }

    let speaker: Speaker
    let engine: any SpeechEngine
    let clock: MeetingClock
    let report: @Sendable (Event) -> Void

    /// Returns once the source has stopped and every word is written down.
    func run(_ events: AsyncStream<AudioEvent>) async {
        await withDiscardingTaskGroup { group in
            var stretch: Stretch?
            for await event in events {
                switch event {
                case .lost(let reason):
                    report(.lost(speaker, reason))
                case .refused:
                    report(.refused(speaker))
                case .sound(let sound):
                    report(.level(speaker, Level(sound)))
                    let start = clock.position(of: sound.start)
                    if stretch?.goesOn(at: start) != true {
                        stretch?.input.finish()
                        let next = Stretch(start: start)
                        group.addTask { [sound = next.sound, input = next.input] in
                            await write(sound, from: start, orFinish: input)
                        }
                        stretch = next
                    }
                    stretch?.add(sound)
                }
            }
            stretch?.input.finish()
        }
    }

    private func write(_ sound: AsyncStream<Sound>, from start: TimeInterval,
                       orFinish input: AsyncStream<Sound>.Continuation) async {
        do {
            for try await phrase in engine.phrases(in: sound, by: speaker) {
                report(.phrase(phrase.moved(by: start)))
            }
        } catch {
            input.finish()
            if !(error is CancellationError) { report(.stuck(error.localizedDescription)) }
        }
    }
}
