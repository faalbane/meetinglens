import Foundation
import Testing
@testable import MeetingLens

/// Real transcription of spoken files. Slow, and needs the English speech model of macOS, so it only
/// runs with MEETINGLENS_SPEECH_TESTS=1.
@MainActor
@Suite(.serialized, .enabled(if: ProcessInfo.processInfo.environment["MEETINGLENS_SPEECH_TESTS"] == "1"))
struct SpeechTests {
    private static let others = "Good morning. Does the third of March work for your team? We would like to start the pilot in the Chicago warehouse."
    private static let you = "Yes, the third of March works. I will send you the contract by Friday."

    private func recorder(_ you: Recording?, _ others: Recording?, isRealTime: Bool = false) -> Recorder {
        Recorder(engine: { AppleSpeech(language: "en_US") }) { speaker in
            FileSource((speaker == .you ? you : others) ?? .silence(1), isRealTime: isRealTime)
        }
    }

    private func text(_ recorder: Recorder, by speaker: Speaker) -> String {
        recorder.transcript.segments.filter { $0.speaker == speaker }.map(\.text).joined(separator: " ")
    }

    /// The share of the spoken words that were written down.
    private func share(of spoken: String, in written: String) -> Double {
        let wanted = Sentence.words(in: spoken), found = Set(Sentence.words(in: written))
        return Double(wanted.filter(found.contains).count) / Double(wanted.count)
    }

    private func finish(_ recorder: Recorder) async {
        await recorder.stop()
        #expect(recorder.state == .idle)
        #expect(recorder.speechTrouble == nil)
    }

    @Test func writesDownTwoPeopleWhoSpeakAtTheSameTime() async throws {
        let recorder = recorder(try .say(Self.you, voice: "Samantha"), try .say(Self.others, voice: "Daniel"))
        await recorder.start()
        await finish(recorder)
        #expect(share(of: Self.you, in: text(recorder, by: .you)) > 0.8)
        #expect(share(of: Self.others, in: text(recorder, by: .others)) > 0.8)
        #expect(!text(recorder, by: .you).contains("Chicago"))
        #expect(!text(recorder, by: .others).contains("contract"))
    }

    @Test func removesTheEchoAndKeepsTheAnswer() async throws {
        let question = try Recording.say(Self.others, voice: "Daniel")
        let answer = try Recording.say(Self.you, voice: "Samantha")
        let microphone = (.silence(question.duration + 0.4) + answer).mixed(with: question, delay: 0.12, gain: 0.35)
        let recorder = recorder(microphone, question)
        await recorder.start()
        await finish(recorder)
        #expect(share(of: Self.others, in: text(recorder, by: .others)) > 0.8)
        let mine = text(recorder, by: .you)
        #expect(share(of: Self.you, in: mine) > 0.8, "\(mine)")
        #expect(!mine.contains("Chicago") && !mine.contains("morning"), "\(mine)")
    }

    @Test func showsWordsWhileTheyAreSpoken() async throws {
        let talk = try Recording.say(Self.you, voice: "Samantha")
        let recorder = recorder(talk, nil, isRealTime: true)
        let watching = Task {
            var drafts: Set<String> = []
            while !Task.isCancelled {
                drafts.formUnion(recorder.transcript.speaking.map(\.text))
                try? await Task.sleep(for: .milliseconds(20))
            }
            return drafts
        }
        await recorder.start()
        try await Task.sleep(for: .seconds(talk.duration + 0.5))
        await finish(recorder)
        watching.cancel()
        #expect(await watching.value.count > 2)
        #expect(share(of: Self.you, in: text(recorder, by: .you)) > 0.8)
    }

    @Test func goesOnAfterAPause() async throws {
        let recorder = recorder(try .say("The first half is about money.", voice: "Samantha"), nil)
        await recorder.start()
        recorder.pause()
        await recorder.resume()
        await finish(recorder)
        #expect(text(recorder, by: .you).lowercased().components(separatedBy: "money").count == 3)
    }

    @Test func endsWhenNothingWasSaid() async {
        let recorder = recorder(.silence(0), .silence(2))
        await recorder.start()
        await finish(recorder)
        #expect(recorder.transcript.segments.isEmpty)
    }

    @Test func knowsTheLanguages() async {
        let languages = await SpeechLanguage.all()
        #expect(languages.count > 10)
        #expect(languages.contains { $0.id == "en_US" && $0.isInstalled })
    }
}

struct SpeechLanguageTests {
    @Test func putsTheLanguagesOfThisMacFirst() {
        let all = ["fr_FR", "de_DE", "en_US", "en_GB"].map { SpeechLanguage(Locale(identifier: $0), isInstalled: false) }
        let sorted = SpeechLanguage.sorted(all, own: ["en_GB", "de_DE"]).map(\.id)
        #expect(sorted.prefix(2) == ["en_GB", "de_DE"])
        #expect(Set(sorted) == Set(all.map(\.id)))
    }
}
