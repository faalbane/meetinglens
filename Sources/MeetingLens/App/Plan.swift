import Combine
import Foundation

/// The license, and the free meetings that are used up.
@MainActor @Observable
final class Plan {
    let license: LicenseStore
    private(set) var isPro: Bool

    private let settings: AppSettings
    @ObservationIgnored private var watch: AnyCancellable?

    /// `isDemoOfPro`: shows Pro without a key, in the demo.
    init(license: LicenseStore, settings: AppSettings, isDemoOfPro: Bool = false) {
        self.license = license
        self.settings = settings
        isPro = license.isPro || isDemoOfPro
        watch = license.$plan.dropFirst().sink { [weak self] plan in
            MainActor.assumeIsolated { self?.isPro = plan != nil || isDemoOfPro }
        }
    }

    var access: Access { Access(isPro: isPro, tried: settings.triedMeetings) }

    func countAIUse(_ meeting: Meeting.ID) {
        if !isPro, !settings.triedMeetings.contains(meeting) { settings.triedMeetings.append(meeting) }
    }
}
