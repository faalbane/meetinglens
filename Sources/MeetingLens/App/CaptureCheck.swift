#if DEBUG
import AppKit

/// `--capture-check <seconds>` records with the real microphone and the real sound of this Mac and
/// prints what arrives, one JSON object for each line. Nothing is saved. It asks for both
/// permissions, so it belongs on a Mac that nobody uses.
@MainActor
final class CaptureCheck {
    private struct Line: Encodable {
        var second: Int?
        var levels: [String: Loudest]?
        var segment: Segment?
        var problem: String?
        var speech: String?
    }

    private struct Loudest: Encodable {
        var peak: Float = 0
        var loudness: Float = 0

        mutating func hear(_ level: Level) {
            peak = max(peak, level.peak)
            loudness = max(loudness, level.loudness)
        }
    }

    private let seconds: Int
    private var recorder = CaptureCheck.makeRecorder()
    private var printed: [Segment] = []
    private var lastProblems: Set<String> = []
    private var lastSpeech = ""

    /// Does not return when this was asked for.
    static func runIfAsked() {
        guard let flag = CommandLine.arguments.firstIndex(of: "--capture-check"), flag + 1 < CommandLine.arguments.count,
              let seconds = Int(CommandLine.arguments[flag + 1]) else { return }
        Task {
            await CaptureCheck(seconds: seconds).run()
            exit(0)
        }
        NSApplication.shared.setActivationPolicy(.accessory)
        NSApplication.shared.run()
    }

    private init(seconds: Int) {
        self.seconds = seconds
    }

    private static func makeRecorder() -> Recorder {
        Recorder(engine: { AppleSpeech(language: "en_US") }, source: { $0.realSource(microphone: nil) })
    }

    private func run() async {
        await open()
        for second in 1...max(seconds, 1) {
            var levels = Dictionary(uniqueKeysWithValues: Speaker.allCases.map { ($0.rawValue, Loudest()) })
            for _ in 0..<20 {
                try? await Task.sleep(for: .milliseconds(50))
                for (speaker, level) in recorder.levels { levels[speaker.rawValue]?.hear(level) }
            }
            say(Line(second: second, levels: levels))
            report()
        }
        let recorder = recorder
        let stop = Task { await recorder.stop() }
        for _ in 0..<600 where recorder.isBusy { try? await Task.sleep(for: .milliseconds(50)) }
        recorder.stopWaiting()
        await stop.value
        report()
    }

    /// Goes on with the sound of the Mac when nobody lets it use the microphone.
    private func open() async {
        let first = recorder
        Task { await first.start() }
        for _ in 0..<200 where first.state == .idle || first.state == .preparing { try? await Task.sleep(for: .milliseconds(50)) }
        if case .failed(let error) = first.state { say(Line(problem: error.localizedDescription)) }
        guard first.state != .recording else { return }
        if first.state == .preparing { say(Line(problem: "Nobody has answered the question about the microphone.")) }
        Task { await first.stop() }
        recorder = Self.makeRecorder()
        Task { [recorder] in await recorder.start([.others]) }
    }

    private func report() {
        for segment in recorder.transcript.segments where !printed.contains(segment) {
            printed.append(segment)
            say(Line(segment: segment))
        }
        var problems = Set(recorder.troubles.values)
        if recorder.cannotHearOthers { problems.insert("The other people cannot be heard.") }
        if let trouble = recorder.speechTrouble { problems.insert(trouble) }
        if case .failed(let error) = recorder.state { problems.insert(error.localizedDescription) }
        for problem in problems.subtracting(lastProblems).sorted() { say(Line(problem: problem)) }
        lastProblems = problems
        let speech = "\(recorder.speech)"
        if speech != lastSpeech { say(Line(speech: speech)) }
        lastSpeech = speech
    }

    private func say(_ line: Line) {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.sortedKeys, .withoutEscapingSlashes]
        guard let data = try? encoder.encode(line) else { return }
        FileHandle.standardOutput.write(data + Data("\n".utf8))
    }
}
#endif
