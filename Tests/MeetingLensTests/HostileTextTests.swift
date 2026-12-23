import Foundation
import Testing
@testable import MeetingLens

/// Anyone in a call can say anything, and a model can answer anything. No text may keep the app busy.
struct HostileTextTests {
    @Test(arguments: [" ", "1", "1:", "1,111", "[1:11 ", "[1:11, 1:11", "https://.", "in 1", "so ", "by Friday at 1", "{\"a\":["])
    func takesNoTime(_ piece: String) {
        let text = String(repeating: piece, count: 20_000)
        // The time this thread worked, which is the same on a busy Mac.
        let start = clock_gettime_nsec_np(CLOCK_THREAD_CPUTIME_ID)
        for length in [260, text.count] {
            let sentence = Sentence(speaker: .others, start: 0, end: 1, text: String(text.prefix(length)))
            _ = sentence.plainText
            _ = FigureFinder().hasFigure(sentence)
        }
        _ = DueDate().phrase(in: text)
        _ = CitedText(text, lines: [TranscriptText.Line(time: 71, text: "a")])
        _ = SafeLinks.text(text)
        _ = try? DraftReader.draft(from: text)
        #expect(clock_gettime_nsec_np(CLOCK_THREAD_CPUTIME_ID) - start < 5_000_000_000)
    }
}
