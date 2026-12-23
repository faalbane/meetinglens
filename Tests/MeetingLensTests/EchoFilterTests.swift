import Foundation
import Testing
@testable import MeetingLens

struct EchoFilterTests {
    private let question = say("Does March third work for you?", by: .others, at: 10)

    private func clean(_ mine: Phrase, _ others: Phrase...) -> String? {
        EchoFilter.clean(mine, others: others.flatMap(\.words))?.text
    }

    @Test func dropsAnEcho() {
        #expect(clean(say("Does March third work for you?", by: .you, at: 10.1), question) == nil)
    }

    @Test func dropsAnEchoFromASlowSpeaker() {
        #expect(clean(say("Does March third work for you?", by: .you, at: 10.6), question) == nil)
    }

    @Test func dropsAnEchoThatWasMisheard() {
        #expect(clean(say("Thus March bird works for you", by: .you, at: 10.1), question) == nil)
        let long = say("We need the security review done before the pilot starts.", by: .others, at: 20)
        #expect(clean(say("we need this scurry view done before a violet starts", by: .you, at: 20.2), long) == nil)
    }

    @Test func dropsAnEchoThroughNoise() {
        let said = say("Our drivers told us that the new app is much faster but the map does not load", by: .others, at: 50)
        let heard = say("I was drunk that told us that the mu rat is much faster but the map does not load", by: .you, at: 49.9)
        #expect(clean(heard, said) == nil)
    }

    @Test func dropsAnEchoOfTwoSentences() {
        let echo = say("Thanks for joining. Does March third work for you?", by: .you, at: 9.2)
        #expect(clean(echo, say("Thanks for joining.", by: .others, at: 9.1), question) == nil)
    }

    @Test func dropsAShortEcho() {
        #expect(clean(say("Exactly.", by: .you, at: 30.1), say("Exactly.", by: .others, at: 30)) == nil)
        #expect(clean(say("Thank you.", by: .you, at: 30.1), say("Thank you.", by: .others, at: 30)) == nil)
    }

    @Test func keepsAnAnswerThatRepeatsTheQuestion() {
        let answer = say("Yes, March third works.", by: .you, at: 12)
        #expect(clean(answer, question) == "Yes, March third works.")
        #expect(clean(say("March third works for you?", by: .you, at: 11.9), question) == "March third works for you?")
    }

    @Test func keepsAOneWordAnswer() {
        #expect(clean(say("Ready.", by: .you, at: 40.5), say("Ready?", by: .others, at: 40)) == "Ready.")
        #expect(clean(say("Yes.", by: .you, at: 12), question) == "Yes.")
    }

    @Test func keepsTheAnswerWhenTheEchoIsInTheSamePhrase() {
        let heard = join(say("Does March third work for you?", by: .you, at: 10.1), say("Yes, March third works.", by: .you, at: 12.1))
        #expect(clean(heard, question) == "Yes, March third works.")
        let oneWord = join(say("Does March third work for you?", by: .you, at: 10.1), say("Yes.", by: .you, at: 12.1))
        #expect(clean(oneWord, question) == "Yes.")
    }

    @Test func keepsWhatWasSaidBeforeTheEcho() {
        let heard = join(say("I will send it tonight.", by: .you, at: 8), say("Does March third work for you?", by: .you, at: 10.1))
        #expect(clean(heard, question) == "I will send it tonight.")
    }

    @Test func keepsTheSameWordsSaidFirst() {
        let first = say("Does March third work for you?", by: .you, at: 9.2)
        #expect(clean(first, question) == first.text)
    }

    @Test func keepsASentenceSaidOverTheOthersAfterTheirEcho() {
        let review = say("The security review has to be finished before the pilot starts because our lawyers ask for it", by: .others, at: 60)
        let heard = join(say("The security review has to be finished", by: .you, at: 60.1), say("Sorry, can I add something here?", by: .you, at: 62.3))
        #expect(clean(heard, review) == "Sorry, can I add something here?")
    }

    @Test func keepsASentenceWithSmallWordsThatTheOthersAlsoUse() {
        let harbor = say("the map does not load when it is in the harbor", by: .others, at: 70)
        let answer = say("The fix is in the next version.", by: .you, at: 71.9)
        #expect(clean(answer, harbor) == answer.text)
    }

    @Test func keepsWhatIsSaidOverTheOthers() {
        let over = say("Sorry, can I just add something here", by: .you, at: 10.3)
        #expect(clean(over, question) == over.text)
    }

    @Test func keepsTheSameWordsSaidMuchLater() {
        let later = say("Does March third work for you?", by: .you, at: 25)
        #expect(clean(later, question) == later.text)
    }

    @Test func worksWithoutSpacesBetweenWords() {
        func japanese(_ speaker: Speaker, at start: TimeInterval) -> Phrase {
            let words = ["来週", "の", "月曜日", "は", "大丈夫", "ですか", "。"].enumerated().map {
                Word(text: $1, start: start + Double($0) * 0.3, end: start + Double($0) * 0.3 + 0.3)
            }
            return Phrase(speaker: speaker, words: words, isFinal: true)
        }
        #expect(clean(japanese(.you, at: 5.1), japanese(.others, at: 5)) == nil)
        #expect(clean(japanese(.you, at: 8), japanese(.others, at: 5)) == "来週の月曜日は大丈夫ですか。")
    }

    @Test func aPhraseWithoutWordsLeavesNothing() {
        #expect(clean(say("Does March third work for you? .......", by: .you, at: 10.1), question) == nil)
    }
}
