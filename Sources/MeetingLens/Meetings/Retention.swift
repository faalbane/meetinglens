import Foundation

/// How long meetings are kept. For ever, unless the person decides otherwise.
enum Retention: Int, CaseIterable, Identifiable {
    case forever = 0
    case month = 30
    case quarter = 90
    case year = 365

    var id: Int { rawValue }

    var name: String {
        switch self {
        case .forever: "Never"
        case .month: "After 30 days"
        case .quarter: "After 90 days"
        case .year: "After a year"
        }
    }

    /// The meetings whose time is up. One that is being recorded is never among them.
    func expired(_ meetings: [Meeting], now: Date) -> Set<Meeting.ID> {
        guard self != .forever else { return [] }
        let limit = now.addingTimeInterval(-TimeInterval(rawValue) * 86_400)
        return Set(meetings.filter { $0.started < limit && $0.status != .recording }.map(\.id))
    }
}
