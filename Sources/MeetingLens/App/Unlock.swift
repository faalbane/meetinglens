import Combine
import Foundation

// What turns Pro on. The downloaded version takes a license key. The one from the App Store sells Pro
// itself, because Apple allows no keys there.

#if APPSTORE
typealias Unlock = Purchase

extension Purchase {
    static var real: Purchase { Purchase(shop: AppStoreShop()) }
    static var demo: Purchase { Purchase(shop: DemoShop()) }

    var isProChanges: some Publisher<Bool, Never> { $isPro.dropFirst() }
}
#else
typealias Unlock = LicenseStore

extension LicenseStore {
    static var real: LicenseStore { LicenseStore(product: .meetingLens) }
    static var demo: LicenseStore { LicenseStore(product: .meetingLens, defaults: MemoryDefaults()) }

    var isProChanges: some Publisher<Bool, Never> { $plan.map { $0 != nil }.dropFirst() }
}
#endif
