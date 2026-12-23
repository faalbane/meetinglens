import SwiftUI

/// The first launch: what the app does, and the two permissions it needs, each asked for by its own button.
struct Welcome: View {
    @State var permissions: Permissions
    let start: () -> Void

    var body: some View {
        WelcomeView(title: "Notes for your meetings, made on your Mac", points: [
            .init(symbol: "waveform", title: "Hears both sides", text: "You and the other people, in any app. No bot joins the call."),
            .init(symbol: "text.quote", title: "Speech becomes text on this Mac", text: "The sound is never saved."),
            .init(symbol: "hand.raised", title: "You decide what leaves it", text: "Nothing does, unless you connect an AI service of your own."),
        ], button: "Get started", start: start) {
            VStack(spacing: 0) {
                PermissionRow(symbol: "mic", title: "Microphone", reason: "To write down what you say.", state: permissions.microphone,
                              allow: permissions.askForMicrophone) { NSWorkspace.shared.open(SettingsPage.microphone) }
                Divider().padding(.leading, 44)
                PermissionRow(symbol: "speaker.wave.2", title: "Other people's voices", reason: "To write down what they say.", state: permissions.systemAudio,
                              allow: permissions.askForSystemAudio) { NSWorkspace.shared.open(SettingsPage.systemAudio) }
            }
            .background(Color.card, in: .rect(cornerRadius: 12))
        }
        .tint(.you)
        .onReceive(NotificationCenter.default.publisher(for: NSApplication.didBecomeActiveNotification)) { _ in permissions.look() }
    }
}

private struct PermissionRow: View {
    let symbol: String
    let title: String
    let reason: String
    let state: Permissions.State
    let allow: () -> Void
    let openSettings: () -> Void

    var body: some View {
        HStack(spacing: 12) {
            Image(systemName: symbol).font(.title3).foregroundStyle(Color.you).frame(width: 24).accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 1) {
                Text(title).fontWeight(.medium)
                Text(state == .refused ? "Turned off in System Settings." : reason).font(.callout).foregroundStyle(Color.softText)
            }
            Spacer(minLength: 8)
            switch state {
            case .notAsked: Button("Allow", action: allow).accessibilityLabel("Allow \(title)")
            case .asking: ProgressView().controlSize(.small)
            case .allowed: Label("Allowed", systemImage: "checkmark.circle.fill").foregroundStyle(Color.you)
            case .refused: Button("Open Settings", action: openSettings)
            }
        }
        .padding(12)
    }
}

/// What the person has allowed so far.
@MainActor @Observable
final class Permissions {
    enum State { case notAsked, asking, allowed, refused }

    private(set) var microphone: State
    /// macOS does not say whether this was allowed before. It is known only after asking.
    private(set) var systemAudio = State.notAsked
    private let isDemo: Bool

    init(isDemo: Bool) {
        self.isDemo = isDemo
        microphone = isDemo ? .allowed : Self.current
    }

    /// Something may have changed in System Settings.
    func look() {
        guard !isDemo, microphone != .asking else { return }
        microphone = Self.current
        if systemAudio == .refused { askForSystemAudio() }
    }

    func askForMicrophone() {
        ask(\.microphone, MicrophonePermission.request)
    }

    func askForSystemAudio() {
        ask(\.systemAudio, SystemAudioPermission.request)
    }

    private func ask(_ which: ReferenceWritableKeyPath<Permissions, State>, _ request: @escaping @Sendable () async -> Bool) {
        guard !isDemo else { return self[keyPath: which] = .allowed }
        self[keyPath: which] = .asking
        Task { self[keyPath: which] = await request() ? .allowed : .refused }
    }

    private static var current: State {
        switch MicrophonePermission.state {
        case .notAsked: .notAsked
        case .allowed: .allowed
        case .refused: .refused
        }
    }
}
