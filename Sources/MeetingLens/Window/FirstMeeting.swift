import SwiftUI

/// Three steps for someone who has not recorded a meeting yet.
struct FirstMeeting: View {
    private struct Step {
        let symbol: String
        let title: String
        let text: String
    }

    private static let steps = [
        Step(symbol: "video", title: "Join your call", text: "In any app, as always. Nobody else joins with you."),
        Step(symbol: "record.circle", title: "Press Start", text: "What everyone says appears next to your own notes."),
        Step(symbol: "sparkles", title: "Press Stop, then make notes", text: "With decisions, action items and open questions."),
    ]

    var body: some View {
        HStack(alignment: .top, spacing: 12) {
            ForEach(Self.steps, id: \.title) { step in
                VStack(alignment: .leading, spacing: 6) {
                    Image(systemName: step.symbol).font(.title3).foregroundStyle(Color.you).frame(height: 22).accessibilityHidden(true)
                    Text(step.title).font(.headline)
                    Text(step.text).font(.callout).foregroundStyle(Color.softText).fixedSize(horizontal: false, vertical: true)
                }
                .padding(16)
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
                .background(Color.card, in: .rect(cornerRadius: 14))
                .accessibilityElement(children: .combine)
            }
        }
        .fixedSize(horizontal: false, vertical: true)
        .frame(maxWidth: 680)
        .padding(.horizontal, 36)
    }
}
