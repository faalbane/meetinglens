#if APPSTORE
import StoreKit

/// Where Pro is sold. The demo and the tests bring their own.
@MainActor
protocol Shop {
    /// In the person's currency, such as "$49.00".
    func price() async throws -> String
    /// Whether this Apple Account has bought Pro, as far as this Mac knows. Works offline too.
    func owns() async -> Bool
    func buy(in window: NSWindow?) async throws -> ShopAnswer
    /// Asks Apple again what this account has bought. Only after a click: it can ask the person to sign in.
    func refresh() async throws
    /// What happens elsewhere, or later: somebody approves it, it is bought on another Mac, or refunded.
    var news: AsyncStream<ShopNews> { get }
}

enum ShopAnswer { case bought, needsApproval, cancelled }
enum ShopNews { case bought, refunded }

/// What to tell the person when the store says no. Nothing when they changed their mind.
enum ShopError: LocalizedError, Equatable {
    case noAnswer, notSoldHere, notAllowed, notConfirmed, other(String)

    init?(_ error: any Error) {
        switch error {
        case StoreKitError.userCancelled, is CancellationError: return nil
        case StoreKitError.networkError: self = .noAnswer
        case StoreKitError.notAvailableInStorefront, Product.PurchaseError.productUnavailable: self = .notSoldHere
        case Product.PurchaseError.purchaseNotAllowed: self = .notAllowed
        case let error as ShopError: self = error
        default: self = .other(error.localizedDescription)
        }
    }

    var errorDescription: String? {
        switch self {
        case .noAnswer: "The App Store does not answer. Check your internet connection and try again."
        case .notSoldHere: "MeetingLens Pro is not for sale in the App Store of your country."
        case .notAllowed: "Purchases are turned off on this Mac."
        case .notConfirmed: "Apple could not confirm the purchase. Try Restore Purchases."
        case .other(let reason): "The App Store could not finish this. \(reason)"
        }
    }
}

/// Apple's store. One thing is for sale: Pro, bought once and kept.
@MainActor
final class AppStoreShop: Shop {
    static let productID = "co.nextuptechnologies.meetinglens.pro"

    private var product: Product?

    func price() async throws -> String { try await findProduct().displayPrice }

    func owns() async -> Bool { await Self.owns(besides: nil) }

    func buy(in window: NSWindow?) async throws -> ShopAnswer {
        let product = try await findProduct()
        let result = if let window { try await product.purchase(confirmIn: window) } else { try await product.purchase() }
        switch result {
        case .success(.verified(let transaction)):
            await transaction.finish()
            return .bought
        case .success(.unverified): throw ShopError.notConfirmed
        case .pending: return .needsApproval
        case .userCancelled: return .cancelled
        @unknown default: return .cancelled
        }
    }

    func refresh() async throws { try await AppStore.sync() }

    var news: AsyncStream<ShopNews> {
        AsyncStream { input in
            let listening = Task {
                for await update in Transaction.updates {
                    guard case .verified(let transaction) = update, transaction.productID == Self.productID else { continue }
                    if transaction.revocationDate == nil {
                        input.yield(.bought)
                    } else if await !Self.owns(besides: transaction.originalID) {
                        input.yield(.refunded)
                    }
                    await transaction.finish()
                }
            }
            input.onTermination = { _ in listening.cancel() }
        }
    }

    private func findProduct() async throws -> Product {
        if let product { return product }
        // The store also answers with an empty list when it cannot be reached.
        guard let found = try await Product.products(for: [Self.productID]).first else { throw ShopError.noAnswer }
        product = found
        return found
    }

    /// `refunded`: a purchase that no longer counts, even when the list still has it.
    private static func owns(besides refunded: UInt64?) async -> Bool {
        for await entitlement in Transaction.currentEntitlements(for: productID) {
            if case .verified(let transaction) = entitlement, transaction.revocationDate == nil, transaction.originalID != refunded { return true }
        }
        return false
    }
}

/// Sells nothing. In the demo, buying only shows what Pro looks like.
@MainActor
final class DemoShop: Shop {
    private var isBought = false

    func price() async -> String { "$49.00" }
    func owns() async -> Bool { isBought }
    func refresh() async {}
    var news: AsyncStream<ShopNews> { AsyncStream { $0.finish() } }

    func buy(in window: NSWindow?) async -> ShopAnswer {
        isBought = true
        return .bought
    }
}
#endif
