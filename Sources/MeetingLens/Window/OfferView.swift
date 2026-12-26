import SwiftUI

/// Shown only when someone uses something that belongs to Pro.
struct OfferView: View {
    let model: AppModel

    var body: some View {
        VStack(spacing: 18) {
            Image(nsImage: NSApp.applicationIconImage).resizable().frame(width: 72, height: 72).accessibilityHidden(true)
            VStack(spacing: 6) {
                Text("Pro writes your notes for every meeting").font(.title2.weight(.semibold)).multilineTextAlignment(.center)
                OfferPrice(unlock: model.plan.unlock).font(.title3).foregroundStyle(Color.softText)
            }
            VStack(alignment: .leading, spacing: 10) {
                point("Notes by Apple Intelligence or your own AI service, for every meeting")
                point("Ask questions about any meeting")
                point("Every meeting saved to a folder of your choice, for Obsidian and other notes apps")
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            Text("Transcripts, highlights, search and export stay free.").font(.callout).foregroundStyle(Color.softText)
            OfferButtons(unlock: model.plan.unlock) { model.sheet = nil }
        }
        .padding(26)
        .frame(width: 440)
        .onChange(of: model.plan.isPro) { _, isPro in if isPro { model.sheet = nil } }
    }

    private func point(_ text: String) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: 10) {
            Image(systemName: "checkmark").fontWeight(.semibold).foregroundStyle(Color.you).accessibilityHidden(true)
            Text(text).fixedSize(horizontal: false, vertical: true)
        }
    }
}

#if !APPSTORE
/// The price in the offer.
private struct OfferPrice: View {
    let unlock: LicenseStore

    var body: some View { Text("$49 once, no subscription.") }
}

/// The buttons of the offer. The key arrives by email and goes in here.
private struct OfferButtons: View {
    let unlock: LicenseStore
    let close: () -> Void
    @State private var hasKey = false

    var body: some View {
        if hasKey { LicenseSection(license: unlock) }
        HStack {
            Button("Not now", role: .cancel, action: close).keyboardShortcut(.cancelAction)
            Spacer()
            if !hasKey { Button("I have a key") { hasKey = true } }
            Button("Buy for $49") { NSWorkspace.shared.open(NextUp.pricing) }
                .buttonStyle(.borderedProminent)
                .keyboardShortcut(hasKey ? nil : .defaultAction)
        }
        .controlSize(.large)
    }
}
#endif
