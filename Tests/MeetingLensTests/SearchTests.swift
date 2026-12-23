import Foundation
import Testing
@testable import MeetingLens

struct SearchTests {
    private let kickoff = meeting("Pilot kickoff", (.others, "We start in Café Luna."), (.you, "The budget is forty thousand dollars."))
    private var review: Meeting {
        var review = meeting("Design review", (.you, "The button is too small."))
        review.ownNotes = "Budget: ask again\nColors are fine"
        review.notes = Notes(actions: [Todo(text: "Redraw the icon")], writer: .highlights, written: tuesday)
        return review
    }

    private func find(_ text: String) -> [String] {
        let meetings = [kickoff, review]
        return (Search(text)?.hits(in: meetings) ?? []).map { hit in
            "\(meetings.first { $0.id == hit.meeting }!.title): \(hit.line ?? "title")"
        }
    }

    @Test func nothingToLookFor() {
        #expect(Search("") == nil)
        #expect(Search("  \n") == nil)
    }

    @Test func looksInEveryPart() {
        #expect(find("design") == ["Design review: title"])
        #expect(find("icon") == ["Design review: Redraw the icon"])
        #expect(find("budget").count == 2)
        #expect(find("nowhere").isEmpty)
    }

    @Test func ignoresCaseAndAccents() {
        #expect(find("CAFE luna") == ["Pilot kickoff: We start in Café Luna."])
    }

    @Test func needsEveryWordSomewhere() {
        #expect(find("pilot dollars") == ["Pilot kickoff: …is forty thousand dollars."])
        #expect(find("pilot button").isEmpty)
    }

    @Test func cutsLongLinesInFrontOfTheWord() {
        #expect(find("dollars") == ["Pilot kickoff: …is forty thousand dollars."])
    }

    @Test func marksEveryMatch() {
        let text = "Budget, budget and more"
        #expect(Search("budget more")?.matches(in: text).map { String(text[$0]) } == ["Budget", "budget", "more"])
    }
}

struct DayTests {
    private func day(_ days: Int, _ hour: Int = 9) -> Date {
        Calendar.current.date(byAdding: DateComponents(day: days, hour: hour - 14), to: tuesday)!
    }

    @Test func callsDaysByTheirUsualNames() {
        let meetings = [day(0), day(0, 8), day(-1), day(-2), day(-6), day(-7), day(-300)].map { meeting(at: $0) }
        let days = Day.days(of: meetings, now: tuesday)
        #expect(days.map(\.meetings.count) == [2, 1, 1, 1, 1, 1])
        #expect(days.prefix(2).map(\.title) == ["Today", "Yesterday"])
        #expect(days[2].title == day(-2).formatted(.dateTime.weekday(.wide)))
        #expect(days[4].title == day(-7).formatted(.dateTime.weekday().month().day()))
        #expect(days[5].title.contains("2025"))
    }
}

struct TurnTests {
    private func said(_ speaker: Speaker, _ start: TimeInterval, _ text: String) -> Segment {
        Segment(speaker: speaker, start: start, end: start + 2, text: text)
    }

    @Test func joinsWhatOneSideSays() {
        let turns = Turn.turns(in: [said(.others, 0, "Hello."), said(.others, 3, "Shall we start?"), said(.you, 6, "Yes."), said(.others, 9, "Good.")])
        #expect(turns.map(\.text) == ["Hello. Shall we start?", "Yes.", "Good."])
        #expect(turns.map(\.start) == [0, 6, 9])
        #expect(turns[0].end == 5)
    }

    @Test func startsAParagraphAfterAPause() {
        #expect(Turn.turns(in: [said(.you, 0, "One."), said(.you, 8, "Two.")]).count == 2)
    }

    @Test func keepsParagraphsShort() {
        let long = (0..<20).map { said(.others, Double($0) * 2, "This is a sentence of about fifty letters, as usual.") }
        let turns = Turn.turns(in: long)
        #expect(turns.count == 3)
        #expect(turns.allSatisfy { $0.text.count < 480 })
    }

    @Test func putsNoSpaceBetweenJapaneseSentences() {
        #expect(Turn.turns(in: [said(.you, 0, "はい。"), said(.you, 2, "そうです。")]).map(\.text) == ["はい。そうです。"])
    }
}

struct TimecodeTests {
    @Test func writesAndReads() {
        #expect(TimeInterval(5.9).timecode == "0:05")
        #expect(TimeInterval(754).timecode == "12:34")
        #expect(TimeInterval(3725).timecode == "1:02:05")
        #expect(TimeInterval(timecode: "12:34") == 754)
        #expect(TimeInterval(timecode: "1:02:05") == 3725)
        for wrong in ["", "12", "a:b", "1:2:3:4", "-1:30", "1:"] { #expect(TimeInterval(timecode: wrong) == nil) }
    }

    @Test func namesLengths() {
        #expect(TimeInterval(20).lengthText == "Under a minute")
        #expect(TimeInterval(1500).lengthText == "25 min")
        #expect(TimeInterval(3600).lengthText == "1 h")
        #expect(TimeInterval(3900).lengthText == "1 h 5 min")
    }
}
