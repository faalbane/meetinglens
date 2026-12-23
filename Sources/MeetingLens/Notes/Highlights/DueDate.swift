import Foundation

/// Finds by when something is due, in the words that were used: "by Friday", "tomorrow morning".
struct DueDate {
    private static let days = "(?:mon|tues|wednes|thurs|fri|satur|sun)day"
    private static let months = "(?:january|february|march|april|may|june|july|august|september|october|november|december)"
    private static let ordinals = "(?:first|second|third|fourth|fifth|sixth|seventh|eighth|ninth|tenth|eleventh|twelfth|thirteenth|fourteenth|fifteenth|"
        + "sixteenth|seventeenth|eighteenth|nineteenth|twentieth|thirtieth|(?:twenty|thirty)[- ](?:first|second|third|fourth|fifth|sixth|seventh|eighth|ninth))"
    private static let hour = "(?:\\d{1,2}(?::\\d\\d)?(?: ?[ap]\\.?m\\b\\.?)?|noon|(?:one|two|three|four|five|six|seven|eight|nine|ten|eleven|twelve)\\b)"
    private static let moments = [
        "(?:the )?end of (?:the |this |next )?(?:day|week|month|quarter|year)",
        "\(months) (?:the )?(?:\\d{1,2}(?:st|nd|rd|th)?|\(ordinals))\\b",
        "the \\d{1,2}(?:st|nd|rd|th)\\b",
        "(?:next |this )?\(days)(?: (?:morning|afternoon|evening|night))?(?: at \(hour))?",
        "(?:next|this) (?:week|month|quarter|year)",
        "tomorrow(?: (?:morning|afternoon|evening|night)| at \(hour))?", "tonight", "today", "this (?:morning|afternoon|evening)",
        "eod", "close of business",
    ].joined(separator: "|")
    private static let waits = "(?:within|in) (?:a|an|one|two|three|four|five|six|\\d+) (?:hour|day|week|month)s?"

    private let expression = try? NSRegularExpression(
        pattern: "\\b(?:(?:by|before|on|no later than|until|for) )?(?:\(moments))\\b|\\b\(waits)\\b", options: .caseInsensitive)

    func phrase(in text: String) -> String? {
        let all = NSRange(text.startIndex..., in: text)
        // The last one counts: "The meeting on Monday showed that I need it by Friday."
        guard let match = expression?.matches(in: text, range: all).last, let range = Range(match.range, in: text) else { return nil }
        let phrase = text[range]
        return phrase.hasPrefix("On ") || phrase.hasPrefix("By ") ? phrase.prefix(1).lowercased() + phrase.dropFirst() : String(phrase)
    }
}
