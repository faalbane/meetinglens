import Foundation
import Testing
@testable import MeetingLens

/// The demo is what people see on the website and what App Review looks at.
struct DemoTests {
    @Test func everyMeetingIsComplete() {
        for demo in DemoWeek.meetings {
            let lines = demo.transcript.split(separator: "\n").count
            let meeting = demo.meeting(now: .now)
            #expect(meeting.segments.count == lines && lines > 5, "\(demo.title)")
            #expect(zip(meeting.segments, meeting.segments.dropFirst()).allSatisfy { $0.start < $1.start }, "\(demo.title)")
            #expect(meeting.started < .now && meeting.status == .finished)
        }
    }

    @Test func theNotesPointToTheirPlaces() throws {
        let kickoff = DemoWeek.meetings[0].meeting(now: .now)
        let notes = try #require(kickoff.notes)
        #expect(notes.decisions.allSatisfy { $0.time != nil })
        #expect(notes.actions.filter { $0.time != nil }.count >= 4)
        let times = Set(Turn.turns(in: kickoff.segments).map(\.start))
        #expect(kickoff.answers.flatMap(\.times).allSatisfy(times.contains))
    }

    @Test func thePreparedAnswersPointToTheirPlaces() async throws {
        let kickoff = DemoWeek.meetings[0].meeting(now: .now)
        for question in Question.suggestions {
            let answer = try await Question(model: DemoModel()).answer(question, about: kickoff)
            #expect(answer.times.count > 1 && !answer.text.contains("["), "\(answer.text)")
        }
        let quote = try await Question(model: DemoModel()).answer("How many trucks?", about: kickoff)
        #expect(quote.text.contains("trucks") && quote.times.count == 1)
    }

    @Test func theRecordingWritesItselfAndGoesOnAfterAPause() async throws {
        let talk = DemoTalk(), speech = DemoSpeech(talk: talk)
        func listen(_ seconds: Int) async throws -> [Phrase] {
            let (stream, input) = AsyncStream.makeStream(of: Sound.self)
            for index in 0..<seconds * 10 { input.yield(sound(0.1, at: Double(index) / 10)) }
            input.finish()
            var phrases: [Phrase] = []
            for try await phrase in speech.phrases(in: stream, by: .others) { phrases.append(phrase) }
            return phrases
        }
        let first = try await listen(8)
        #expect(first.filter(\.isFinal).map(\.text) == ["Morning! Did the new version go out last night?"])
        #expect(first.contains { !$0.isFinal && $0.text == "Morning! Did the" })
        let second = try await listen(8)
        #expect(second.filter(\.isFinal).map(\.text) == ["Great. What is left before Thursday?"])
        #expect(abs((second.last?.start ?? 0) - 1) < 0.2)
    }
}
