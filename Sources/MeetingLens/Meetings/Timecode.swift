import Foundation

/// Moments and lengths, the way people write them.
extension TimeInterval {
    /// `2:05`, or `1:02:05` after an hour.
    var timecode: String {
        let seconds = Int(max(self, 0))
        let short = String(format: "%d:%02d", seconds / 60 % 60, seconds % 60)
        return seconds < 3600 ? short : String(format: "%d:%02d:%02d", seconds / 3600, seconds / 60 % 60, seconds % 60)
    }

    /// Reads what `timecode` writes. Nil for anything else.
    init?(timecode: some StringProtocol) {
        let parts = timecode.split(separator: ":", omittingEmptySubsequences: false).map { Int($0) }
        guard (2...3).contains(parts.count), parts.allSatisfy({ $0.map { $0 >= 0 } ?? false }) else { return nil }
        self = TimeInterval(parts.reduce(0) { $0 * 60 + ($1 ?? 0) })
    }

    /// `25 min`, `1 h 5 min`.
    var lengthText: String {
        let minutes = Int((self / 60).rounded())
        if minutes < 1 { return "Under a minute" }
        if minutes < 60 { return "\(minutes) min" }
        return minutes % 60 == 0 ? "\(minutes / 60) h" : "\(minutes / 60) h \(minutes % 60) min"
    }
}
