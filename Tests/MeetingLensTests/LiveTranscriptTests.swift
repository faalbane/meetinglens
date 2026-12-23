import Foundation
import Testing
@testable import MeetingLens

struct LiveTranscriptTests {
    private func lines(_ transcript: LiveTranscript) -> [String] {
        transcript.segments.map { "\($0.speaker.name): \($0.text)" }
    }

    @Test func sortsBothSidesByTime() {
        var transcript = LiveTranscript()
        transcript.add(say("I am fine.", by: .you, at: 5))
        transcript.add(say("How are you?", by: .others, at: 3))
        transcript.add(say("Good to hear.", by: .others, at: 7))
        #expect(lines(transcript) == ["Others: How are you?", "You: I am fine.", "Others: Good to hear."])
    }

    @Test func takesBackAnEchoThatCameFirst() {
        var transcript = LiveTranscript()
        transcript.add(say("Shall we move the launch to April?", by: .you, at: 10.1))
        #expect(lines(transcript).count == 1)
        transcript.add(say("Shall we move the launch to April?", by: .others, at: 10))
        #expect(lines(transcript) == ["Others: Shall we move the launch to April?"])
    }

    @Test func showsWhatIsBeingSaidUntilItIsFinal() {
        var transcript = LiveTranscript()
        transcript.add(say("Shall we", by: .others, at: 1, isFinal: false))
        transcript.add(say("Shall we begin", by: .others, at: 1, isFinal: false))
        #expect(transcript.speaking.map(\.text) == ["Shall we begin"])
        #expect(transcript.segments.isEmpty)
        transcript.add(say("Shall we begin?", by: .others, at: 1))
        #expect(transcript.speaking.isEmpty)
        #expect(lines(transcript) == ["Others: Shall we begin?"])
    }

    @Test func hidesAnEchoWhileItIsBeingSaid() {
        var transcript = LiveTranscript()
        transcript.add(say("Shall we move the launch", by: .others, at: 1, isFinal: false))
        transcript.add(say("Shall we move the", by: .you, at: 1.1, isFinal: false))
        #expect(transcript.speaking.map(\.speaker) == [.others])
    }

    @Test func ignoresNoise() {
        var transcript = LiveTranscript()
        transcript.add(say(".......", by: .you, at: 1))
        transcript.add(say(".......", by: .others, at: 1, isFinal: false))
        #expect(transcript.segments.isEmpty)
        #expect(transcript.speaking.isEmpty)
    }

    @Test func keepsUnfinishedWordsAtTheEnd() {
        var transcript = LiveTranscript()
        transcript.add(say("One more", by: .you, at: 1, isFinal: false))
        transcript.settle()
        #expect(transcript.speaking.isEmpty)
        #expect(lines(transcript) == ["You: One more"])
    }
}
