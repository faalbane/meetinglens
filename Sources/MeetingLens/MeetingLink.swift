import Foundation

/// `meetinglens://meeting?title=Weekly%20planning`. It only fills in a title: any website can open
/// such an address, so it must never start a recording.
struct MeetingLink: Equatable {
    let title: String

    init?(_ url: URL) {
        guard url.scheme?.lowercased() == "meetinglens", url.host()?.lowercased() == "meeting" else { return nil }
        let items = URLComponents(url: url, resolvingAgainstBaseURL: false)?.queryItems ?? []
        let text = items.first { $0.name == "title" }?.value ?? ""
        let visible = text.unicodeScalars.map { scalar in
            CharacterSet.controlCharacters.contains(scalar) || CharacterSet.newlines.contains(scalar) || CharacterSet.illegalCharacters.contains(scalar) ? " " : Character(scalar)
        }
        title = String(String(visible).split(separator: " ").joined(separator: " ").prefix(120))
    }
}
