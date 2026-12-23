import Foundation

/// Finds sentences with amounts, shares and dates that someone may want to look up later.
struct FigureFinder {
    private static let units = "percent|dollars?|euros?|pounds?|cents|people|users?|seats?|customers?|clients?|employees|licenses?|orders|tickets|hours|days|weeks|months"
        + "|years|teams?|stores?|offices?|countries|pages|locations|contracts?|engineers?|points"
    private static let numbers = "two|three|four|five|six|seven|eight|nine|ten|eleven|twelve|fifteen|twenty|thirty|forty|fifty|sixty|seventy|eighty|ninety|hundred|thousand|million|billion|dozen"
    private static let amounts = [
        "[$€£¥]\\s?\\d", "\\d\\s?[€£¥%]", "\\b\\d{1,3}(?:[,.]\\d{3})+\\b", "\\b\\d+(?:[.,]\\d+)?\\s?(?:k|thousand|million|billion|\(units))\\b",
        "\\b(?:\(numbers))[- ](?:\(numbers)|\(units))\\b", "\\b(?:hundred|thousand|million|billion)\\b",
    ].joined(separator: "|")
    /// Times that are only about the call.
    private static let smallTalk = ["give me", "one second", "few minutes", "minutes late", "minutes left", "in a minute", "two seconds", "hear me"]

    private let amount = try? NSRegularExpression(pattern: Self.amounts, options: .caseInsensitive)
    private let date = try? NSDataDetector(types: NSTextCheckingResult.CheckingType.date.rawValue)
    private let days = try? NSRegularExpression(
        pattern: "\\b(?:on|by|next|until|from|every) (?:mon|tues|wednes|thurs|fri|satur|sun)day|\\b(?:january|february|march|april|june|july|august|september|october|november|december) \\w+",
        options: .caseInsensitive)

    func hasFigure(_ sentence: Sentence) -> Bool {
        guard !sentence.isQuestion, sentence.isQuotable, !sentence.contains(Self.smallTalk) else { return false }
        let all = NSRange(sentence.text.startIndex..., in: sentence.text)
        if [amount, days].contains(where: { $0?.firstMatch(in: sentence.text, range: all) != nil }) { return true }
        // "Today" is a date as well, but nobody looks that up.
        return date?.matches(in: sentence.text, range: all).contains { match in
            Range(match.range, in: sentence.text).map { sentence.text[$0].contains(where: \.isNumber) } ?? false
        } ?? false
    }
}
