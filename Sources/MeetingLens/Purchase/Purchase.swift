#if APPSTORE
import AppKit

/// MeetingLens Pro, bought once in the App Store.
@MainActor
final class Purchase: ObservableObject {
    enum Work { case asking, buying, restoring }

    @Published private(set) var isPro = false
    /// Nil until the store has answered.
    @Published private(set) var price: String?
    @Published private(set) var work: Work?
    /// Why it did not work.
    @Published private(set) var problem: String?
    /// Somebody else has to say yes first, such as a parent.
    @Published private(set) var needsApproval = false

    private let shop: any Shop
    private var watch: Task<Void, Never>?

    init(shop: any Shop) {
        self.shop = shop
        let news = shop.news // listens from now on, so that nothing is missed
        watch = Task { [weak self] in
            // An empty answer is no proof: the store may only be slow. Pro goes off only after a refund.
            if await shop.owns() { self?.unlock() }
            for await event in news {
                switch event {
                case .bought: self?.unlock()
                case .refunded: self?.isPro = false
                }
            }
        }
    }

    deinit { watch?.cancel() }

    /// Asks for the price when it is about to be shown. At the start the store may have been too slow to
    /// know about an earlier purchase, so this looks for it once more.
    func findPrice() async {
        if await shop.owns() { return unlock() }
        guard price == nil else { return }
        await run(.asking) { self.price = try await self.shop.price() }
    }

    /// `window`: where Apple asks the person to confirm.
    func buy(in window: NSWindow?) async {
        await run(.buying) {
            switch try await self.shop.buy(in: window) {
            case .bought: self.unlock()
            case .needsApproval: self.needsApproval = true
            case .cancelled: break
            }
        }
    }

    /// For a new Mac, or after macOS was installed again. Apple may ask the person to sign in.
    func restore() async {
        await run(.restoring) {
            var isOwned = await self.shop.owns()
            if !isOwned {
                try await self.shop.refresh()
                isOwned = await self.shop.owns()
            }
            if isOwned { self.unlock() } else { self.problem = "This Apple Account has not bought MeetingLens Pro." }
        }
    }

    private func run(_ work: Work, _ steps: () async throws -> Void) async {
        guard self.work == nil else { return }
        self.work = work
        problem = nil
        do {
            try await steps()
        } catch {
            problem = ShopError(error)?.localizedDescription
        }
        self.work = nil
    }

    private func unlock() {
        isPro = true
        needsApproval = false
        problem = nil
    }
}
#endif
