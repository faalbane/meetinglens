import AppKit

/// The menu items that start and stop a recording, the same in the File menu and in the menu bar.
@MainActor
enum RecordingItems {
    static func items(_ model: AppModel) -> [NSMenuItem] {
        switch model.recorder.state {
        case .idle, .failed:
            [ActionItem(startTitle(model.draft.title), symbol: "record.circle") { model.startRecording() }.with("r", [.command, .shift])]
        case .preparing, .finishing:
            [NSMenuItem(title: model.recorder.state == .preparing ? "Getting Ready" : "Finishing", action: nil, keyEquivalent: "")]
        case .recording, .paused:
            [
                ActionItem(model.recorder.state == .paused ? "Resume" : "Pause", symbol: model.recorder.state == .paused ? "play" : "pause") { model.togglePause() }.with("p", [.command, .shift]),
                ActionItem("Stop Recording", symbol: "stop") { model.stopRecording() }.with("r", [.command, .shift]),
            ]
        }
    }

    private static func startTitle(_ meeting: String) -> String {
        meeting.isBlank ? "Start Recording" : "Start Recording \u{201C}\(meeting.prefix(40))\u{201D}"
    }
}

extension NSMenuItem {
    func with(_ key: String, _ modifiers: NSEvent.ModifierFlags) -> Self {
        keyEquivalent = key
        keyEquivalentModifierMask = modifiers
        return self
    }
}
