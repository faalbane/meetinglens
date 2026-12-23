import Foundation

/// What this copy of the app may do. The windows and the engine ask the same questions here, so they
/// can never disagree.
struct Access: Equatable, Sendable {
    static let freeMeetings = 3

    let isPro: Bool
    /// The meetings on which AI notes or questions were used so far.
    let tried: [Meeting.ID]

    /// Notes by Apple Intelligence or an AI service, and questions about a meeting.
    func allowsAI(for meeting: Meeting.ID) -> Bool {
        isPro || tried.contains(meeting) || tried.count < Self.freeMeetings
    }

    /// Saving every meeting to a folder.
    var allowsFolder: Bool { isPro }

    var freeMeetingsLeft: Int { max(Self.freeMeetings - tried.count, 0) }
}
