import AppKit
import SwiftUI

/// The window with all meetings. Closing it does not stop anything.
@MainActor
final class MainWindow: NSObject, NSWindowDelegate {
    let window: NSWindow
    private let model: AppModel

    /// `remembersPlace`: opens where it was the last time.
    init(_ model: AppModel, remembersPlace: Bool) {
        self.model = model
        let content = NSHostingController(rootView: MainView(model: model))
        content.sceneBridgingOptions = [.toolbars]
        window = NSWindow(contentViewController: content)
        super.init()
        window.delegate = self
        window.title = NextUp.appName
        window.titleVisibility = .hidden
        window.styleMask = [.titled, .closable, .miniaturizable, .resizable, .fullSizeContentView]
        window.toolbarStyle = .unified
        window.titlebarSeparatorStyle = .none
        window.isReleasedWhenClosed = false
        window.setContentSize(NSSize(width: 1120, height: 740))
        window.center()
        if remembersPlace { window.setFrameAutosaveName("Main") }
        // Text fades out under the title bar. On the page for a recording nothing moves there, and
        // the bar would keep a line from the page before it.
        follow(self) { $0.window.titlebarAppearsTransparent = $0.model.shownMeeting == nil }
    }

    func show() {
        NSApp.activate(ignoringOtherApps: true)
        window.makeKeyAndOrderFront(nil)
    }

    /// Opens behind the app that is in front, and leaves the keyboard with it.
    func showBehind() {
        window.orderFront(nil)
        if window.isKeyWindow { model.windowWasSeen() }
    }

    func windowDidBecomeKey(_ notification: Notification) {
        model.windowWasSeen()
    }

    /// Also when it was closed, hidden, minimized or covered by another window.
    func windowDidChangeOcclusionState(_ notification: Notification) {
        model.isWindowVisible = window.occlusionState.contains(.visible)
    }
}
