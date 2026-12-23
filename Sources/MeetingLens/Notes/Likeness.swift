import Foundation

/// Whether two sentences say the same thing, as far as their words can tell.
enum Likeness {
    static func isSame(_ a: String, _ b: String) -> Bool {
        let first = Relevance.words(in: a), second = Relevance.words(in: b)
        guard !first.isEmpty, !second.isEmpty else { return a == b }
        return Double(first.intersection(second).count) >= 0.65 * Double(min(first.count, second.count))
    }
}
