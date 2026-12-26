import StoreKit
import StoreKitTest
import Testing
@testable import MeetingLens

/// Buys Pro in the store that Xcode brings for tests. Needs the app around it, so `swift test` cannot do this.
@MainActor
@Suite(.serialized, .timeLimit(.minutes(2)))
struct AppStoreTests {
    private let session: SKTestSession

    init() throws {
        let file = try #require(Bundle(for: Marker.self).url(forResource: "MeetingLens", withExtension: "storekit"))
        session = try SKTestSession(contentsOf: file)
        session.resetToDefaultState()
        session.disableDialogs = true
        session.clearTransactions()
    }

    @Test func buysPro() async throws {
        let purchase = Purchase(shop: AppStoreShop())
        await purchase.findPrice()
        #expect(purchase.price == "$49.00")
        await purchase.buy(in: nil)
        #expect(purchase.isPro && purchase.problem == nil)
        // The next start finds it without asking anybody.
        let next = Purchase(shop: AppStoreShop())
        #expect(await eventually { next.isPro })
    }

    @Test func aRefundTurnsProOff() async throws {
        let purchase = Purchase(shop: AppStoreShop())
        await purchase.buy(in: nil)
        #expect(purchase.isPro)
        let transaction = try #require(session.allTransactions().first)
        try session.refundTransaction(identifier: transaction.identifier)
        #expect(await eventually { !purchase.isPro })
    }

    @Test func anApprovedPurchaseArrivesByItself() async throws {
        session.askToBuyEnabled = true
        let purchase = Purchase(shop: AppStoreShop())
        await purchase.buy(in: nil)
        #expect(purchase.needsApproval && !purchase.isPro)
        let transaction = try #require(session.allTransactions().first)
        try session.approveAskToBuyTransaction(identifier: transaction.identifier)
        #expect(await eventually { purchase.isPro && !purchase.needsApproval })
    }
}

private final class Marker {}
