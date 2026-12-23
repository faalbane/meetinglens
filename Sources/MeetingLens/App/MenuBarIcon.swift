import AppKit

/// The icon at the top of the screen: idle, ready for a meeting that a link has announced, or recording
/// with the time.
@MainActor
final class MenuBarIcon: NSObject, NSMenuDelegate {
    private let model: AppModel
    private var item: NSStatusItem?
    private var ticking: Timer?

    init(_ model: AppModel) {
        self.model = model
        super.init()
        follow(self) { $0.draw() }
    }

    private func draw() {
        let state = model.recorder.state
        guard model.settings.showsMenuBarIcon else {
            item.map(NSStatusBar.system.removeStatusItem)
            item = nil
            return tick(false)
        }
        let button = (item ?? makeItem()).button
        let (symbol, meaning) = switch state {
        case .recording: ("record.circle.fill", "MeetingLens is recording")
        case .paused: ("pause.circle.fill", "MeetingLens is paused")
        case _ where model.isMeetingReady: ("record.circle", "A meeting is ready to record")
        default: ("waveform", "MeetingLens")
        }
        button?.image = NSImage(systemSymbolName: symbol, accessibilityDescription: meaning)
        button?.contentTintColor = state == .recording ? .systemRed : nil
        button?.toolTip = meaning
        showText()
        tick(state == .recording)
    }

    private func makeItem() -> NSStatusItem {
        let new = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
        new.button?.imagePosition = .imageLeading
        new.button?.font = .monospacedDigitSystemFont(ofSize: NSFont.systemFontSize, weight: .regular)
        new.menu = NSMenu()
        new.menu?.delegate = self
        item = new
        return new
    }

    private func tick(_ isOn: Bool) {
        guard isOn != (ticking != nil) else { return }
        ticking?.invalidate()
        ticking = isOn ? .scheduledTimer(withTimeInterval: 1, repeats: true) { [weak self] _ in MainActor.assumeIsolated { self?.showText() } } : nil
        ticking?.tolerance = 0.2
    }

    private func showText() {
        item?.button?.title = switch model.recorder.state {
        case .recording, .paused: " " + model.recorder.clock.elapsed.timecode
        default: model.isMeetingReady ? " Ready" : ""
        }
    }

    func menuNeedsUpdate(_ menu: NSMenu) {
        let open = ActionItem("Open MeetingLens", symbol: "macwindow") { [model] in model.showWindow() }
        menu.items = RecordingItems.items(model) + [open, .separator()] + NextUpMenu.closingItems { [model] in model.showSettings() }
    }
}
