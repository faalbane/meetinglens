import Foundation

/// Text that came from a transcript or a model. Anyone in the meeting could have put an address into
/// it, so only https ones can be opened.
enum SafeLinks {
    static func text(_ plain: String) -> AttributedString {
        var result = AttributedString(plain)
        for match in plain.matches(of: /https:\/\/[^\s<>"]*[^\s<>".,;:!?)\]]/) {
            guard let link = URL(string: String(match.output)), link.host() != nil, link.user() == nil,
                  let range = Range(match.range, in: result) else { continue }
            result[range].link = link
        }
        return result
    }
}
