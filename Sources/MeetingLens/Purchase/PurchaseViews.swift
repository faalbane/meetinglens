#if APPSTORE
import SwiftUI

/// The price in the offer.
struct OfferPrice: View {
    @ObservedObject var unlock: Purchase

    var body: some View {
        Text(unlock.price.map { "\($0) once, no subscription." } ?? "Pay once, no subscription.")
    }
}

/// The buttons of the offer.
struct OfferButtons: View {
    @ObservedObject var unlock: Purchase
    let close: () -> Void

    var body: some View {
        VStack(spacing: 14) {
            PurchaseNote(purchase: unlock)
            HStack {
                Button("Not now", role: .cancel, action: close).keyboardShortcut(.cancelAction)
                Spacer()
                RestoreButton(purchase: unlock)
                BuyButton(purchase: unlock).buttonStyle(.borderedProminent).keyboardShortcut(.defaultAction)
            }
            .controlSize(.large)
        }
    }
}

/// Pro in the settings: bought, or what it costs.
struct PurchaseSection: View {
    @ObservedObject var purchase: Purchase

    var body: some View {
        if purchase.isPro {
            Label("MeetingLens Pro is active", systemImage: "checkmark.seal.fill")
        } else {
            VStack(alignment: .leading, spacing: 10) {
                Text("Notes and answers for every meeting, and a folder that gets a copy of each one. Pay once, no subscription.")
                    .fixedSize(horizontal: false, vertical: true)
                HStack {
                    BuyButton(purchase: purchase)
                    RestoreButton(purchase: purchase)
                }
                PurchaseNote(purchase: purchase)
            }
        }
    }
}

/// Buys only once the price is known. When the store did not answer, it asks again.
private struct BuyButton: View {
    @ObservedObject var purchase: Purchase

    var body: some View {
        Button(action: press) { Text(title).spins(purchase.work == .buying || purchase.work == .asking) }
            .disabled(purchase.work != nil || purchase.price == nil && purchase.problem == nil)
            .task { await purchase.findPrice() }
    }

    private var title: String {
        if let price = purchase.price { "Buy for \(price)" } else { purchase.problem == nil ? "Buy" : "Try again" }
    }

    private func press() {
        Task { if purchase.price == nil { await purchase.findPrice() } else { await purchase.buy(in: NSApp.keyWindow) } }
    }
}

private struct RestoreButton: View {
    @ObservedObject var purchase: Purchase

    var body: some View {
        Button { Task { await purchase.restore() } } label: { Text("Restore Purchases").spins(purchase.work == .restoring) }
            .disabled(purchase.work != nil)
    }
}

/// Why it did not work, or what it is waiting for.
private struct PurchaseNote: View {
    @ObservedObject var purchase: Purchase

    var body: some View {
        if let problem = purchase.problem {
            ProblemText(problem).fixedSize(horizontal: false, vertical: true)
        } else if purchase.needsApproval {
            Text("Waiting for approval. Pro turns on by itself after that.").font(.callout).foregroundStyle(Color.softText)
        }
    }
}

private extension View {
    /// Keeps its size while something turns in its place.
    func spins(_ isBusy: Bool) -> some View {
        opacity(isBusy ? 0 : 1).overlay { if isBusy { ProgressView().controlSize(.small) } }
    }
}
#endif
