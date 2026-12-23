import Foundation
@testable import MeetingLens

/// Tuesday, March 3, 2026, 14:00 where the tests run.
let tuesday = Calendar.current.date(from: DateComponents(year: 2026, month: 3, day: 3, hour: 14))!

func meeting(_ title: String = "", at start: Date = tuesday, _ lines: (Speaker, String)...) -> Meeting {
    var meeting = Meeting(title: title, started: start, language: "en_US")
    meeting.segments = segments(lines)
    meeting.length = meeting.segments.last?.end ?? 0
    meeting.status = .finished
    return meeting
}

/// Every sentence starts five seconds after the one before.
func segments(_ lines: [(Speaker, String)]) -> [Segment] {
    lines.enumerated().map { index, line in
        Segment(speaker: line.0, start: Double(index * 5), end: Double(index * 5 + 4), text: line.1)
    }
}

/// A folder that is gone when the test is over.
final class TemporaryFolder {
    let url = FileManager.default.temporaryDirectory.appending(path: "MeetingLensTests-\(UUID().uuidString)", directoryHint: .isDirectory)

    init() { try? FileManager.default.createDirectory(at: url, withIntermediateDirectories: true) }
    deinit { try? FileManager.default.removeItem(at: url) }

    var names: [String] { (try? FileManager.default.contentsOfDirectory(atPath: url.path).sorted()) ?? [] }

    func write(_ text: String, to name: String) throws { try Data(text.utf8).write(to: url.appending(path: name)) }
    func read(_ name: String) throws -> String { try String(contentsOf: url.appending(path: name), encoding: .utf8) }
}
