import Foundation
import Testing
@testable import MeetingLens

struct ExportTests {
    private var full: Meeting {
        var full = meeting("Kickoff", (.others, "Can you send the plan?"), (.you, "Yes, by Friday."))
        full.ownNotes = "Budget is tight\n"
        full.notes = Notes(summary: [Point(text: "They want to start soon.")], decisions: [Point(text: "Start in May")],
                           actions: [Todo(text: "Send the plan", owner: "You", due: "by Friday"), Todo(text: "Book a room", isDone: true)],
                           questions: [Point(text: "Who pays?")], writer: .appleIntelligence, written: tuesday)
        full.answers = [Answer(question: "When do we start?", text: "In May.", times: [], writer: .appleIntelligence)]
        return full
    }

    @Test func writesMarkdown() {
        let date = tuesday.formatted(date: .complete, time: .shortened)
        #expect(Export.text(of: full, as: .markdown) == """
        # Kickoff

        \(date), under a minute

        ## My notes

        Budget is tight

        ## Summary

        They want to start soon.

        ## Action items

        - [ ] Send the plan (You, by Friday)
        - [x] Book a room

        ## Decisions

        - Start in May

        ## Open questions

        - Who pays?

        *Written by Apple Intelligence on this Mac. It can make mistakes.*

        ## Questions and answers

        **When do we start?**

        In May.

        ## Transcript

        **Others** 0:00
        Can you send the plan?

        **You** 0:05
        Yes, by Friday.

        """)
    }

    @Test func writesPlainText() {
        let text = Export.text(of: full, as: .plainText)
        #expect(text.contains("DECISIONS\n\n- Start in May"))
        #expect(text.contains("You (0:05)\nYes, by Friday."))
        #expect(!text.contains("#") && !text.contains("**"))
    }

    @Test func canLeaveOutAPart() {
        #expect(!Export.text(of: full, as: .markdown, parts: .notes).contains("## Transcript"))
        let transcript = Export.text(of: full, as: .markdown, parts: .transcript)
        #expect(transcript.contains("Yes, by Friday.") && !transcript.contains("Decisions"))
    }

    @Test func saysWhenTheRecordingWasCutOff() {
        var cut = meeting("", (.you, "Hello"))
        cut.status = .cutOff
        let text = Export.text(of: cut, as: .plainText)
        #expect(text.contains("The recording was cut off."))
        #expect(text.hasPrefix("Meeting at "))
    }

    @Test func makesSafeFileNames() {
        #expect("Q3: plan / review".asFileName == "Q3 plan review")
        #expect("../../etc".asFileName == "etc")
        #expect("  ".asFileName == "Meeting")
        #expect("a\nb\u{0}c".asFileName == "a b c")
        #expect(String(repeating: "x", count: 300).asFileName.count == 80)
    }
}

struct FolderCopyTests {
    private let folder = TemporaryFolder()

    private func update(_ meeting: inout Meeting) throws {
        meeting.copy = try FolderCopy.update(meeting, in: folder.url)
    }

    @Test func followsTheMeeting() throws {
        var kickoff = meeting("Kickoff", (.you, "Hello"))
        try update(&kickoff)
        #expect(folder.names == ["2026-03-03 Kickoff.md"])
        kickoff.title = "Pilot kickoff"
        kickoff.ownNotes = "More"
        try update(&kickoff)
        #expect(folder.names == ["2026-03-03 Pilot kickoff.md"])
        #expect(try folder.read("2026-03-03 Pilot kickoff.md").contains("More"))
    }

    @Test func neverReplacesAFileOfThePerson() throws {
        try folder.write("mine", to: "2026-03-03 Kickoff.md")
        var kickoff = meeting("Kickoff", (.you, "Hello"))
        try update(&kickoff)
        #expect(folder.names == ["2026-03-03 Kickoff 2.md", "2026-03-03 Kickoff.md"])
        #expect(try folder.read("2026-03-03 Kickoff.md") == "mine")
    }

    @Test func leavesAnEditedCopyAlone() throws {
        var kickoff = meeting("Kickoff", (.you, "Hello"))
        try update(&kickoff)
        try folder.write("edited", to: "2026-03-03 Kickoff.md")
        kickoff.title = "Changed"
        try update(&kickoff)
        #expect(folder.names == ["2026-03-03 Kickoff.md"])
        #expect(try folder.read("2026-03-03 Kickoff.md") == "edited")
    }

    @Test func doesNotBringBackADeletedCopy() throws {
        var kickoff = meeting("Kickoff", (.you, "Hello"))
        try update(&kickoff)
        try FileManager.default.removeItem(at: folder.url.appending(path: "2026-03-03 Kickoff.md"))
        kickoff.title = "Changed"
        try update(&kickoff)
        #expect(folder.names.isEmpty)
    }

    @Test func failsWhenTheFolderIsGone() {
        #expect(throws: (any Error).self) {
            try FolderCopy.update(meeting("Kickoff"), in: folder.url.appending(path: "missing"))
        }
    }
}

struct RetentionTests {
    @Test func findsWhatIsTooOld() {
        let old = meeting(at: tuesday - 31 * 86_400), new = meeting(at: tuesday - 29 * 86_400)
        var running = old
        running.status = .recording
        #expect(Retention.month.expired([old, new], now: tuesday) == [old.id])
        #expect(Retention.month.expired([running], now: tuesday).isEmpty)
        #expect(Retention.forever.expired([old], now: tuesday).isEmpty)
        #expect(Retention.year.expired([old], now: tuesday).isEmpty)
    }
}
