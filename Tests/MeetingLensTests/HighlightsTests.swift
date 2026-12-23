import Foundation
import Testing
@testable import MeetingLens

struct HighlightsTests {
    /// `silence`: seconds without a word after the line with that number.
    private func notes(_ text: String, language: String = "en_US", ownNotes: String = "", silence: [Int: Double] = [:]) -> Notes {
        var time = 0.0
        var spoken = Meeting(started: tuesday, language: language)
        spoken.ownNotes = ownNotes
        spoken.segments = text.split(separator: "\n").enumerated().map { index, line in
            let speaker: Speaker = line.hasPrefix("You: ") ? .you : .others
            let words = String(line.dropFirst(speaker == .you ? 5 : 8))
            let length = Double(words.split(separator: " ").count) * 0.4
            defer { time += length + 0.6 + (silence[index] ?? 0) }
            return Segment(speaker: speaker, start: time, end: time + length, text: words)
        }
        return Highlights.notes(for: spoken, now: tuesday)
    }

    private func tasks(_ notes: Notes) -> [String] { notes.actions.map { "\($0.owner ?? "-") | \($0.due ?? "-") | \($0.text)" } }

    @Test func pilotKickoff() {
        let notes = notes("""
        Others: Hi everyone, can you hear me?
        You: Yes, loud and clear. Thanks for making the time.
        Others: Of course. So we are really excited to get this pilot started.
        You: Great. I'll share my screen for a second so we can look at the plan.
        Others: Sure.
        You: The main goal of the pilot is that dispatch can plan a full day of routes in under ten minutes.
        Others: That would be huge for us. Right now planning the routes takes about two hours every morning.
        You: We suggest starting with the Chicago warehouse and forty drivers.
        Others: Chicago makes sense. Let's go with Chicago for the first phase.
        You: Perfect. Can you send us the driver list with phone numbers?
        Others: Yes, you'll have it by Wednesday.
        You: Thanks. I'll set up the accounts as soon as we have it.
        Others: What about the integration with our payroll system?
        You: Good question. I don't know yet.
        Others: Okay. Our budget for the pilot is twelve thousand dollars, by the way.
        You: That works. I'll send you the contract by Friday.
        Others: Great. Priya will review it on our side.
        Others: One more thing. Who is going to train the night shift?
        You: Let's talk about the timeline. We start on March 16 and run for six weeks.
        Others: We agreed to meet every Monday at ten, right?
        You: Yes, every Monday at ten. And I will send the contract on Friday, as I said.
        Others: Sounds good. Thanks everyone.
        You: Thank you. Bye.
        """, silence: [17: 9])
        #expect(notes.decisions.map(\.text) == [
            "Let's go with Chicago for the first phase.",
            "We agreed to meet every Monday at ten, right?",
        ])
        #expect(tasks(notes) == [
            "Others | by Wednesday | Can you send us the driver list with phone numbers?",
            "You | - | I'll set up the accounts as soon as we have it.",
            "You | by Friday | I'll send you the contract by Friday.",
            "Priya | - | Priya will review it on our side.",
        ])
        #expect(notes.questions.map(\.text) == [
            "What about the integration with our payroll system?",
            "Who is going to train the night shift?",
        ])
        #expect(notes.figures.map(\.text).contains("Our budget for the pilot is twelve thousand dollars, by the way."))
        #expect(notes.figures.map(\.text).contains("We start on March 16 and run for six weeks."))
        #expect(notes.summary.map(\.text).contains("The main goal of the pilot is that dispatch can plan a full day of routes in under ten minutes."))
        #expect(notes.actions[2].time.map { $0 > 50 } == true)
    }

    @Test func aTalkInWhichNothingWasAgreed() {
        let notes = notes("""
        You: Hey, how are you?
        Others: Good, good. How was your weekend?
        You: Really nice, we went to the lake. I'll be honest, I needed the break.
        Others: I can imagine. So I wanted to hear how things are going with the new team.
        You: It's going well I think. People are still getting to know each other.
        Others: That takes time. I remember it took us forever.
        You: Yeah. We will see how it goes. I can't say much about the roadmap yet.
        Others: That's fine. If I can help with anything, just call me.
        You: Thanks, I will. That means a lot.
        Others: I would never decide that without you.
        You: True. We haven't decided to change anything. I won't send anything out.
        Others: Me neither. We can talk about it some other time.
        You: Sure. Let me share something funny that happened yesterday.
        Others: Ha, go on.
        You: I'll tell you, the printer caught fire.
        Others: No way. I need to see that. Can you do Friday for lunch?
        You: Friday works. Anyway, I should let you go. I'll be out for the rest of the day.
        Others: Alright, talk soon. Bye.
        """)
        #expect(notes.decisions.isEmpty)
        #expect(tasks(notes).isEmpty)
        #expect(notes.questions.isEmpty)
        #expect(notes.figures.isEmpty)
    }

    @Test func standUpWithARefusalAndAName() {
        let notes = notes("""
        Others: Morning. Shall we start?
        You: Yes. The login page is done. I will deploy it today.
        Others: Nice. I'm still working on the export. The problem is that large files time out.
        You: Could we split the files?
        Others: Maybe. I need to test that first.
        You: Okay. Can you also check the crash in the settings window?
        Others: No, I'm fully booked this week.
        You: Fine, then I'll look into the crash myself.
        Others: Thanks. Should we drop support for the old version?
        You: I'm not sure. Some customers still use it.
        Others: How many customers is that?
        You: About three hundred.
        Others: Then let's keep it for now.
        You: Agreed. Tom needs to update the release notes before Thursday.
        Others: Can you repeat that last part?
        You: Tom needs to update the release notes before Thursday.
        Others: Got it. Priya, can you review the export code?
        """)
        #expect(notes.decisions.map(\.text) == ["Should we drop support for the old version? Let's keep it for now."])
        #expect(tasks(notes) == [
            "You | today | I will deploy it today.",
            "Others | - | I need to test that first.",
            "You | - | I'll look into the crash myself.",
            "Tom | before Thursday | Tom needs to update the release notes before Thursday.",
            "Priya | - | Priya, can you review the export code?",
        ])
        #expect(notes.questions.map(\.text) == ["Could we split the files?"])
    }

    @Test func salesCall() {
        let notes = notes("""
        Others: What would it cost for a team of fifty people?
        You: That would be nine dollars per person and month, so four hundred fifty dollars.
        Others: Hmm. Our current tool costs three hundred.
        You: If you pay for a year, we will give you twenty percent off.
        Others: Interesting. Does it work with Outlook?
        You: Yes, it does.
        Others: And is there a version for our own servers?
        You: Not yet. We are planning one for the end of the year.
        Others: I need to talk to our security team before we decide anything.
        You: Of course. I can send you our security paper this afternoon.
        Others: Please send it to Dana as well.
        You: Will do. What would you need to make a decision?
        Others: A trial would help.
        You: Okay, I'll set up a trial for ten people tomorrow.
        Others: Perfect. Let's talk again next Thursday at three.
        You: I'll send an invite.
        """)
        #expect(notes.decisions.isEmpty)
        #expect(tasks(notes) == [
            "Others | - | I need to talk to our security team before we decide anything.",
            "You | this afternoon | I can send you our security paper this afternoon.",
            "You | - | Please send it to Dana as well.",
            "You | tomorrow | I'll set up a trial for ten people tomorrow.",
            "- | next Thursday at three | Let's talk again next Thursday at three.",
            "You | - | I'll send an invite.",
        ])
        #expect(notes.questions.isEmpty)
        #expect((notes.figures + notes.summary).map(\.text).contains("If you pay for a year, we will give you twenty percent off."))
    }

    @Test func takesBackWhatWasTurnedDown() {
        let notes = notes("""
        You: Let's go with the blue design for the poster.
        Others: Wait, the client asked for green.
        You: Right. We agreed on the green one last week.
        Others: Let's go with that.
        """)
        #expect(notes.decisions.map(\.text) == ["We agreed on the green one last week."])
    }

    @Test func talkAboutTheTalkIsNotADecision() {
        let notes = notes("""
        You: Let's keep it short today, I have to leave at half past.
        Others: Sure. Let's not forget the budget.
        """)
        #expect(notes.decisions.isEmpty)
    }

    @Test func anAnswerThatOnlySaysWhenIsNotAKeySentence() {
        let notes = notes("""
        You: Kim starts on Monday.
        Others: That was quick.
        You: Yes. It was.
        Others: Can you prepare the laptop and the accounts?
        You: I will do that on Friday morning.
        Others: Lovely. And lunch?
        You: We go out.
        Others: Nice.
        """)
        #expect(notes.actions.map(\.due) == ["on Friday morning"])
        #expect(!notes.summary.contains { $0.text.contains("I will do that") })
    }

    @Test func otherLanguagesGetFiguresAndKeySentencesOnly() {
        let notes = notes("""
        Others: Das Budget für das Projekt liegt bei 40.000 Euro.
        You: Gut. Das Projekt beginnt am 16. März.
        Others: Wer kümmert sich um das Projekt in Hamburg?
        You: Ich schicke den Vertrag für das Projekt bis Freitag.
        Others: Das Projekt ist wichtig für die Kunden in Hamburg.
        You: Ja, die Kunden warten schon lange auf das Projekt.
        Others: Dann machen wir das Projekt so.
        You: Bis dann.
        """, language: "de_DE")
        #expect(notes.decisions.isEmpty && notes.actions.isEmpty && notes.questions.isEmpty)
        #expect(notes.figures.contains { $0.text.contains("40.000 Euro") })
        #expect(notes.summary.count == 1)
    }

    @Test func whatThePersonTypedMatters() {
        let talk = """
        You: The office in Lisbon has a new coffee machine.
        Others: The report about the budget is on the shared drive.
        You: The budget covers the office and the report.
        Others: The parking garage is closed for repairs.
        You: The office plants need water.
        Others: The report has a new cover page.
        You: The garage opens again in spring.
        Others: The office is quiet on Fridays.
        """
        #expect(notes(talk, ownNotes: "parking garage?").summary.map(\.text) == ["The parking garage is closed for repairs."])
    }

    @Test func nothingWasSaid() {
        #expect(notes("").isEmpty)
        #expect(notes("You: Hello?\nOthers: Hi.").isEmpty)
    }

    @Test func aLongMeetingTakesNoTime() {
        let line = "Others: I think the warehouse in Chicago needs a better plan for the morning routes.\nYou: I will send the plan by Friday.\n"
        let talk = String(repeating: line, count: 600)
        // The time this thread worked, which is the same on a busy Mac.
        let start = clock_gettime_nsec_np(CLOCK_THREAD_CPUTIME_ID)
        _ = notes(talk)
        #expect(clock_gettime_nsec_np(CLOCK_THREAD_CPUTIME_ID) - start < 10_000_000_000)
    }
}

struct DueDateTests {
    @Test(arguments: [
        ("I need it by Friday.", "by Friday"), ("Send it tomorrow morning, please.", "tomorrow morning"), ("Let's meet next Tuesday at 10.", "next Tuesday at 10"),
        ("We ship before the end of the month.", "before the end of the month"), ("It is due on March 3rd.", "on March 3rd"),
        ("Call them on March third.", "on March third"), ("I can do it within two weeks.", "within two weeks"), ("By Monday I will have it.", "by Monday"),
        ("On Monday we saw that it is due by Thursday.", "by Thursday"), ("See you at noon.", nil), ("I may do it.", nil), ("Sunday school is fun.", "Sunday"),
    ])
    func findsTheWordsThatWereUsed(text: String, phrase: String?) {
        #expect(DueDate().phrase(in: text) == phrase)
    }
}

struct SentenceTests {
    @Test func splitsAndTimesSentences() {
        let sentences = Sentence.sentences(in: [Segment(speaker: .you, start: 10, end: 20, text: "One two. Three four.")])
        #expect(sentences.map(\.text) == ["One two.", "Three four."])
        #expect(sentences.map(\.start) == [10, 14.5])
    }

    @Test func joinsWhatABreathCutInTwo() {
        let sentences = Sentence.sentences(in: [
            Segment(speaker: .you, start: 0, end: 2, text: "I will send you"), Segment(speaker: .you, start: 3, end: 5, text: "the report by Friday."),
        ])
        #expect(sentences.map(\.text) == ["I will send you the report by Friday."])
    }

    @Test func aLanguageWithoutFullStopsIsNotOneSentence() {
        let sentences = Sentence.sentences(in: (0..<100).map {
            Segment(speaker: .you, start: Double($0) * 5, end: Double($0) * 5 + 4, text: "and then we went on with the next page")
        })
        #expect(sentences.count > 10 && sentences.allSatisfy { $0.text.count < 400 })
    }

    @Test func writesOutShortForms() {
        #expect(Sentence(speaker: .you, start: 0, end: 1, text: "Let\u{2019}s go, I can't and she'll say it's Tom's.").words
            == ["let", "us", "go", "i", "can", "not", "and", "she", "will", "say", "it", "is", "tom"])
    }

    @Test func dropsOpeners() {
        #expect(Sentence(speaker: .you, start: 0, end: 1, text: "So, yeah, okay, we ship it.").plainText == "We ship it.")
        #expect(Sentence(speaker: .you, start: 0, end: 1, text: "Okay.").plainText == "Okay.")
        #expect(Sentence(speaker: .you, start: 0, end: 1, text: "So,  well, okay").plainText == "Okay")
    }
}
