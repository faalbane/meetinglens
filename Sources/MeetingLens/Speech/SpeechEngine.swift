import Foundation

/// Turns sound into words. The app has one that runs on this Mac; tests and the demo follow a script.
protocol SpeechEngine: Sendable {
    /// Gets the language ready, downloading its model the first time. Keeps trying when that fails.
    func prepare(report: @escaping @Sendable (SpeechReadiness) -> Void)

    /// The words in one stretch of sound without gaps, timed from its start. Sound waits until the
    /// language is ready. Ends when the sound has ended and every word is final.
    func phrases(in sound: AsyncStream<Sound>, by speaker: Speaker) -> AsyncThrowingStream<Phrase, any Error>

    /// Gives back the memory the language model takes.
    func close()
}

enum SpeechReadiness: Equatable, Sendable {
    case loading
    /// The share of the language model that has arrived, from 0 to 1.
    case downloading(Double)
    case ready
    /// Why there is no text for now. The recording goes on.
    case failed(String)
}
