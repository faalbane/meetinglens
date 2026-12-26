#if APPSTORE
import AppKit
import StoreKit
import Testing
@testable import MeetingLens

/// Only in the App Store version: swift test -Xswiftc -DAPPSTORE
@MainActor
struct PurchaseTests {
    private let shop = FakeShop()

    @Test func buyingTurnsProOn() async {
        let purchase = Purchase(shop: shop)
        let plan = Plan(unlock: purchase, settings: AppSettings(defaults: MemoryDefaults(), standardMaker: .apple))
        await purchase.findPrice()
        #expect(purchase.price == "$49.00" && !purchase.isPro && !plan.access.allowsFolder)
        await purchase.buy(in: nil)
        #expect(purchase.isPro && purchase.work == nil && purchase.problem == nil)
        #expect(plan.isPro && plan.access.allowsFolder)
    }

    @Test func knowsWhatWasBoughtBefore() async {
        shop.isOwned = true
        let purchase = Purchase(shop: shop)
        #expect(await eventually { purchase.isPro })
    }

    @Test func findsItLaterWhenTheStoreWasSlow() async {
        let purchase = Purchase(shop: shop)
        await purchase.findPrice()
        #expect(!purchase.isPro)
        shop.isOwned = true
        await purchase.findPrice()
        #expect(purchase.isPro)
    }

    @Test func onlyARefundTurnsItOffAgain() async {
        shop.isOwned = true
        let purchase = Purchase(shop: shop)
        #expect(await eventually { purchase.isPro })
        shop.isOwned = false // the store has forgotten it for a moment
        await purchase.restore()
        #expect(purchase.isPro)
        shop.tell(.refunded)
        #expect(await eventually { !purchase.isPro })
    }

    /// Apple's list of purchases can be a second late.
    @Test func believesThePurchaseBeforeTheListHasIt() async {
        shop.forgetsPurchases = true
        let purchase = Purchase(shop: shop)
        await purchase.buy(in: nil)
        #expect(purchase.isPro)
    }

    @Test func waitsForSomebodyToApprove() async {
        shop.answer = .needsApproval
        let purchase = Purchase(shop: shop)
        await purchase.buy(in: nil)
        #expect(!purchase.isPro && purchase.needsApproval && purchase.problem == nil)
        shop.tell(.bought)
        #expect(await eventually { purchase.isPro && !purchase.needsApproval })
    }

    @Test func changingYourMindIsNotAProblem() async {
        shop.answer = .cancelled
        let purchase = Purchase(shop: shop)
        await purchase.buy(in: nil)
        #expect(!purchase.isPro && !purchase.needsApproval && purchase.problem == nil && purchase.work == nil)
        shop.error = StoreKitError.userCancelled // when Apple asked for the password
        await purchase.restore()
        #expect(purchase.problem == nil && purchase.work == nil)
    }

    @Test func restoringFindsItOrSaysSo() async {
        let purchase = Purchase(shop: shop)
        await purchase.restore()
        #expect(purchase.problem == "This Apple Account has not bought MeetingLens Pro.")
        shop.isOwned = true
        await purchase.restore()
        #expect(purchase.isPro && purchase.problem == nil)
    }

    @Test(arguments: [
        (StoreKitError.networkError(URLError(.notConnectedToInternet)) as any Error, "internet"),
        (StoreKitError.notAvailableInStorefront, "country"), (Product.PurchaseError.productUnavailable, "country"), (ShopError.notConfirmed, "Restore"),
        (Product.PurchaseError.purchaseNotAllowed, "turned off"), (StoreKitError.unknown, "could not finish"),
    ])
    func saysWhyItDidNotWork(error: any Error, word: String) async {
        shop.error = error
        let purchase = Purchase(shop: shop)
        await purchase.findPrice()
        #expect(purchase.price == nil && purchase.problem != nil)
        await purchase.buy(in: nil)
        #expect(purchase.problem?.contains(word) == true && !purchase.isPro && purchase.work == nil, "\(purchase.problem ?? "nothing")")
        shop.error = nil
        await purchase.buy(in: nil)
        #expect(purchase.isPro && purchase.problem == nil)
    }
}

@MainActor
private final class FakeShop: Shop {
    var isOwned = false
    var answer = ShopAnswer.bought
    var error: (any Error)?
    var forgetsPurchases = false
    let news: AsyncStream<ShopNews>
    private let input: AsyncStream<ShopNews>.Continuation

    init() { (news, input) = AsyncStream.makeStream(of: ShopNews.self) }

    func tell(_ event: ShopNews) { input.yield(event) }
    func owns() async -> Bool { isOwned }
    func refresh() async throws { if let error { throw error } }

    func price() async throws -> String {
        if let error { throw error }
        return "$49.00"
    }

    func buy(in window: NSWindow?) async throws -> ShopAnswer {
        if let error { throw error }
        if answer == .bought { isOwned = !forgetsPurchases }
        return answer
    }
}
#endif
