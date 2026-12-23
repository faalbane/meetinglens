import AVFAudio
import Foundation
import Speech
import Synchronization

/// Turns sound into words on this Mac with Apple's speech framework. Nothing is sent anywhere.
final class AppleSpeech: SpeechEngine {
    private static let retryPause: Duration = .seconds(15)

    private let locale: Locale
    /// Ends with the format the model listens to, once the model is ready.
    private let preparation = Mutex<Task<AVAudioFormat, any Error>?>(nil)

    init(language: String) {
        locale = Locale(identifier: language)
    }

    func prepare(report: @escaping @Sendable (SpeechReadiness) -> Void) {
        let model = SpeechModel(locale: locale)
        let task = Task {
            while true {
                do {
                    let format = try await model.load(report: report)
                    // The first time takes several seconds, so it is not left to the first words.
                    try await self.transcribe(Self.silence, in: format) { _ in }
                    report(.ready)
                    return format
                } catch where !Task.isCancelled {
                    report(.failed(error.localizedDescription))
                    try await Task.sleep(for: Self.retryPause)
                }
            }
        }
        preparation.withLock { $0 = task }
    }

    func phrases(in sound: AsyncStream<Sound>, by speaker: Speaker) -> AsyncThrowingStream<Phrase, any Error> {
        let preparation = preparation.withLock { $0 }
        return AsyncThrowingStream { continuation in
            let work = Task {
                do {
                    guard let format = try await preparation?.value else { throw CancellationError() }
                    try await self.transcribe(sound, in: format) { continuation.yield(Phrase($0, by: speaker)) }
                    continuation.finish()
                } catch {
                    continuation.finish(throwing: error)
                }
            }
            continuation.onTermination = { _ in work.cancel() }
        }
    }

    func close() {
        preparation.withLock { $0?.cancel() }
    }

    private static var silence: AsyncStream<Sound> {
        AsyncStream { input in
            let buffer = AVAudioPCMBuffer(pcmFormat: SoundConverter.speechFormat, frameCapacity: 3200)!
            buffer.frameLength = buffer.frameCapacity
            input.yield(Sound(buffer: buffer, start: 0))
            input.finish()
        }
    }

    private func transcribe(_ sound: AsyncStream<Sound>, in format: AVAudioFormat, onResult: @escaping @Sendable (SpeechTranscriber.Result) -> Void) async throws {
        var iterator = sound.makeAsyncIterator()
        // Without any sound at all the framework would never finish.
        guard var piece = await iterator.next() else { return }
        let transcriber = SpeechModel.transcriber(for: locale)
        let analyzer = SpeechAnalyzer(modules: [transcriber], options: SpeechModel.options)
        let (input, feed) = AsyncStream.makeStream(of: AnalyzerInput.self)
        let reading = Task {
            for try await result in transcriber.results { onResult(result) }
        }
        try await withTaskCancellationHandler {
            try await analyzer.start(inputSequence: input)
            var converter = SoundConverter(to: format)
            while true {
                if let ready = converter.convert(piece) { feed.yield(AnalyzerInput(buffer: ready.buffer)) }
                guard let next = await iterator.next() else { break }
                piece = next
            }
            feed.finish()
            try await analyzer.finalizeAndFinishThroughEndOfInput()
            try await reading.value
        } onCancel: {
            reading.cancel()
            Task { await analyzer.cancelAndFinishNow() }
        }
    }
}

/// The model for one language.
struct SpeechModel {
    enum Failure: LocalizedError {
        case notOnThisMac
        case notDownloaded(String, reason: String)

        var errorDescription: String? {
            switch self {
            case .notOnThisMac: "This Mac cannot turn speech into text."
            case .notDownloaded(let language, let reason):
                "The speech model for \(language) could not be downloaded. MeetingLens keeps trying and holds on to the sound until then. \(reason)"
            }
        }
    }

    /// Never let macOS 26 keep a model for the next analyzer. When both sides speak it hands the same one
    /// to two of them, and then one side stays empty or the whole app crashes.
    static let options = SpeechAnalyzer.Options(priority: .userInitiated, modelRetention: .whileInUse)

    let locale: Locale

    static func transcriber(for locale: Locale) -> SpeechTranscriber {
        SpeechTranscriber(locale: locale, transcriptionOptions: [], reportingOptions: [.volatileResults, .fastResults], attributeOptions: [.audioTimeRange])
    }

    /// Makes sure that the model is on this Mac, and downloads it from Apple the first time. Returns
    /// the format it listens to.
    func load(report: @escaping @Sendable (SpeechReadiness) -> Void) async throws -> AVAudioFormat {
        report(.loading)
        guard SpeechTranscriber.isAvailable else { throw Failure.notOnThisMac }
        let transcriber = Self.transcriber(for: locale)
        if await !SpeechLanguage.isInstalled(locale) {
            try await download(for: transcriber, report: report)
            report(.loading)
        }
        guard let format = await SpeechAnalyzer.bestAvailableAudioFormat(compatibleWith: [transcriber]) else { throw Failure.notOnThisMac }
        return format
    }

    private func download(for transcriber: SpeechTranscriber, report: @escaping @Sendable (SpeechReadiness) -> Void) async throws {
        report(.downloading(0))
        do {
            // macOS lets an app hold on to a few languages only. This one matters most now.
            let held = await AssetInventory.reservedLocales
            if held.count >= AssetInventory.maximumReservedLocales, let first = held.first { await AssetInventory.release(reservedLocale: first) }
            guard let request = try await AssetInventory.assetInstallationRequest(supporting: [transcriber]) else { return }
            let watch = request.progress.observe(\.fractionCompleted) { progress, _ in report(.downloading(progress.fractionCompleted)) }
            defer { watch.invalidate() }
            try await request.downloadAndInstall()
        } catch {
            throw Failure.notDownloaded(SpeechLanguage.name(of: locale), reason: error.localizedDescription)
        }
    }
}

private extension Phrase {
    init(_ result: SpeechTranscriber.Result, by speaker: Speaker) {
        var time = result.range.start.seconds
        let words = result.text.runs.map { run in
            let start = run.audioTimeRange?.start.seconds ?? time
            time = run.audioTimeRange?.end.seconds ?? time
            return Word(text: String(result.text[run.range].characters), start: start, end: time)
        }
        self.init(speaker: speaker, words: words, isFinal: result.isFinal)
    }
}
