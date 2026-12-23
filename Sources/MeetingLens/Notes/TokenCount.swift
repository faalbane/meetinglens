import Foundation

/// Models count in tokens, and each one counts differently. This guess is rather too high than too low.
enum TokenCount {
    static func estimate(_ text: some StringProtocol) -> Int {
        var letters = 0
        var symbols = 0
        for scalar in text.unicodeScalars {
            // Chinese, Japanese and Korean take about one token for each character.
            if scalar.value >= 0x2E80 { symbols += 1 } else { letters += 1 }
        }
        return symbols + (letters + 2) / 3
    }
}
