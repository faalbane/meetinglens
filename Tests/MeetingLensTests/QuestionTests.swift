import Foundation
import Testing
@testable import MeetingLens

struct QuestionTests {
    private func talk(filler: Int = 0) -> Meeting {
        var lines: [(Speaker, String)] = [(.others, "Welcome to the weekly call."), (.you, "The invoice from the printer is wrong."), (.others, "I will call the printer on Monday.")]
        lines += (0..<filler).map { ($0.isMultiple(of: 2) ? .you : .others, "We looked at slide \($0) of the long presentation together.") }
        lines += [(.others, "How much is the rent?"), (.you, "Four thousand a month.")]
        var talk = meeting("Weekly")
        talk.segments = segments(lines)
        return talk
    }

    @Test func answersWithTheMomentsItIsBasedOn() async throws {
        let model = FakeModel(reply: { _ in "The others will call the printer on Monday [0:10]. The invoice is wrong [0:05]." })
        let answer = try await Question(model: model).answer("Who calls the printer?", about: talk())
        #expect(answer.text == "The others will call the printer on Monday. The invoice is wrong.")
        #expect(answer.times == [5, 10])
        #expect(answer.question == "Who calls the printer?")
        let text = try #require(model.requests.first?.text)
        #expect(text.contains("[0:20] You: Four thousand a month."))
        #expect(text.hasSuffix("Question: Who calls the printer?"))
    }

    @Test func dropsMomentsThatDoNotExist() {
        let lines = [TranscriptText.Line(time: 10, text: "a"), TranscriptText.Line(time: 3700, text: "b")]
        let cited = CitedText("One [0:10, 1:01:40]. Two (0:11). Three [9:99] [45:00]. At 0:10 sharp [sic].", lines: lines)
        #expect(cited.times == [10, 3700])
        #expect(cited.text == "One. Two. Three. At 0:10 sharp [sic].")
    }

    @Test func sendsOnlyWhatMattersWhenThereIsLittleRoom() async throws {
        let model = FakeModel(capacity: 400, reply: { _ in "Four thousand." })
        _ = try await Question(model: model).answer("What is the rent?", about: talk(filler: 200))
        let text = try #require(model.requests.first?.text)
        #expect(TokenCount.estimate(text) < 460)
        #expect(text.contains("How much is the rent?"))
        #expect(text.contains("Four thousand a month."))
    }

    @Test func triesWithLessWhenItIsTooLong() async throws {
        let model = FakeModel(capacity: 2000, reply: { request in
            if TokenCount.estimate(request.text) > 600 { throw ModelError.tooLong }
            return "Fine."
        })
        #expect(try await Question(model: model).answer("What is the rent?", about: talk(filler: 200)).text == "Fine.")
        #expect(model.requests.count > 1)
    }

    @Test func remembersTheLastQuestion() async throws {
        var asked = talk()
        asked.answers = [Answer(question: "Who calls the printer?", text: "The others.", times: [], writer: .appleIntelligence)]
        let model = FakeModel(reply: { _ in "On Monday." })
        _ = try await Question(model: model).answer("And when?", about: asked)
        #expect(model.requests.first?.text.contains("Who calls the printer?\nThe others.") == true)
    }

    @Test func anEmptyAnswerIsAnError() async {
        await #expect(throws: ModelError.unreadable) { try await Question(model: FakeModel(reply: { _ in "[0:05]" })).answer("Why?", about: talk()) }
    }
}

struct RelevanceTests {
    private let transcript = TranscriptText(segments([
        (.others, "Let me start with the weather."), (.you, "It rains."), (.others, "The Lisbon office needs new chairs."), (.you, "How many chairs?"),
        (.others, "Twelve."), (.you, "Then the parking."), (.others, "The parking is full."), (.you, "And lunch."), (.others, "Lunch is at noon."),
    ]))

    @Test func findsTheLinesAndTheirNeighbors() {
        let found = Relevance(transcript).lines(for: "How many chairs does the Lisbon office need?", capacity: 45)
        #expect(found.lines.map(\.time) == [10, 15, 20])
    }

    @Test func ignoresEndingsCaseAndAccents() {
        #expect(Relevance.words(in: "The Chairs in the CAFÉ were painted") == ["chair", "cafe", "paint"])
    }

    @Test func fillsUpWhenNothingMatches() {
        #expect(Relevance(transcript).lines(for: "Summary?", capacity: 1000).lines.count == 9)
    }
}
