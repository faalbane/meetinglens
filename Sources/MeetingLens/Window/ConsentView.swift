import SwiftUI

/// Shown once, before the first recording.
struct ConsentView: View {
    let model: AppModel
    @State private var wasCopied = false

    private static let message = "Hi, I am taking notes with an app that turns what we say into text on my Mac. It does not keep the sound. Is that all right with everyone?"

    var body: some View {
        VStack(spacing: 18) {
            Image(systemName: "person.2.wave.2").font(.system(size: 34)).foregroundStyle(Color.you).accessibilityHidden(true)
            VStack(spacing: 8) {
                Text("Tell people you are taking notes").font(.title2.weight(.semibold))
                Text("In some places everyone has to agree. Nobody in the call can see that MeetingLens is running, so it is up to you to say it.")
                    .foregroundStyle(Color.softText).multilineTextAlignment(.center).fixedSize(horizontal: false, vertical: true)
            }
            Text(Self.message).font(.callout).textSelection(.enabled).fixedSize(horizontal: false, vertical: true)
                .padding(14).frame(maxWidth: .infinity, alignment: .leading)
                .background(Color.card, in: .rect(cornerRadius: 12))
            Button(wasCopied ? "Copied" : "Copy a message for the chat", systemImage: wasCopied ? "checkmark" : "doc.on.doc") {
                Clipboard.copy(Self.message)
                wasCopied = true
            }
            HStack {
                Button("Not now", role: .cancel) { model.sheet = nil }.keyboardShortcut(.cancelAction)
                Spacer()
                Button("Start recording") {
                    model.settings.hasSeenConsent = true
                    model.sheet = nil
                    model.startRecording()
                }
                .buttonStyle(.borderedProminent)
                .keyboardShortcut(.defaultAction)
            }
            .controlSize(.large)
        }
        .padding(26)
        .frame(width: 430)
    }
}
