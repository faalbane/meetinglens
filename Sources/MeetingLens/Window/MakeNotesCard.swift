import SwiftUI

/// Offers to make notes, and says who makes them and where the text goes.
struct MakeNotesCard: View {
    let model: AppModel
    let meeting: Meeting

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Turn the transcript into notes").font(.headline)
            Text("What was said, what was decided, who does what, and what is still open.").foregroundStyle(Color.softText)
            HStack(spacing: 12) {
                Button { model.makeNotes(for: meeting.id) } label: {
                    Label("Make notes", systemImage: "sparkles").padding(.horizontal, 6).frame(height: 22)
                }
                .buttonStyle(.borderedProminent)
                .controlSize(.large)
                MakerMenu(model: model)
            }
            Text(MakerNote.text(for: .notes, model: model)).font(.caption).foregroundStyle(Color.softText)
                .fixedSize(horizontal: false, vertical: true)
        }
        .padding(20)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Color.card, in: .rect(cornerRadius: 16))
    }
}

/// Chooses who writes the notes.
struct MakerMenu: View {
    let model: AppModel

    var body: some View {
        @Bindable var settings = model.settings
        Picker("Written by", selection: $settings.maker) {
            ForEach(AppSettings.Maker.allCases) { Text($0.name).tag($0) }
        }
        .fixedSize()
    }
}

/// Says what happens to the text, right where the button is that does it.
@MainActor
enum MakerNote {
    enum Use { case notes, questions }

    static func text(for use: Use, model: AppModel) -> String {
        [place(for: use, model: model), trial(model)].compactMap { $0 }.joined(separator: " ")
    }

    private static func place(for use: Use, model: AppModel) -> String {
        switch model.settings.maker {
        case .highlights where use == .notes: "Simple rules pick the most telling sentences. No AI, and nothing leaves this Mac."
        case .highlights: "Questions need Apple Intelligence or your own AI service. Choose one in Settings."
        case .apple: "Apple Intelligence works on this Mac. Nothing leaves it."
        case .service:
            if let host = try? ServiceAddress(model.settings.serviceAddress).host {
                "The text of this meeting is sent to \(host). The sound never is: it was not kept."
            } else {
                "Your AI service is not set up yet. Do that in Settings."
            }
        }
    }

    /// How much of the free version is left, once it matters.
    private static func trial(_ model: AppModel) -> String? {
        guard model.settings.maker != .highlights, !model.plan.isPro else { return nil }
        let left = model.plan.access.freeMeetingsLeft
        return left == 0 ? "Your 3 free meetings are used up." : "Free for \(left) more \(left == 1 ? "meeting" : "meetings")."
    }
}
