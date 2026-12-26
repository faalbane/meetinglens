import Combine
import Foundation

/// Whether Pro is on, and the free meetings that are used up.
@MainActor @Observable
final class Plan {
    let unlock: Unlock
    private(set) var isPro: Bool

    private let settings: AppSettings
    @ObservationIgnored private var watch: AnyCancellable?

    /// `isDemoOfPro`: shows Pro without buying it, in the demo.
    init(unlock: Unlock, settings: AppSettings, isDemoOfPro: Bool = false) {
        self.unlock = unlock
        self.settings = settings
        isPro = unlock.isPro || isDemoOfPro
        watch = unlock.isProChanges.sink { [weak self] isPro in
            MainActor.assumeIsolated { self?.isPro = isPro || isDemoOfPro }
        }
    }

    var access: Access { Access(isPro: isPro, tried: settings.triedMeetings) }

    func countAIUse(_ meeting: Meeting.ID) {
        if !isPro, !settings.triedMeetings.contains(meeting) { settings.triedMeetings.append(meeting) }
    }
}
