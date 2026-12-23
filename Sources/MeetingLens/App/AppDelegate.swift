import AppKit
import SwiftUI

@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate {
    private let model: AppModel
    private let shortcut: RecordingShortcut
    private var mainMenu: MainMenu?
    private var icon: MenuBarIcon?
    private var window: MainWindow?
    private var settings: HostWindow?
    private var welcome: HostWindow?

    override init() {
        let model = AppModel(NextUp.isDemo ? Demo.parts() : .real)
        self.model = model
        shortcut = RecordingShortcut { model.toggleRecording() }
        super.init()
    }

    func applicationDidFinishLaunching(_ notification: Notification) {
        guard !SingleInstance.handOver() else { return NSApp.terminate(nil) }
        #if DEBUG
        guard Shots.folder == nil else { return takePictures() }
        #endif
        model.showWindow = { [weak self] in self?.showWindow() }
        model.showSettings = { [weak self] in self?.showSettings() }
        mainMenu = MainMenu(model)
        icon = MenuBarIcon(model)
        follow(self) { $0.shortcut.use($0.model.settings.shortcut) }
        Task {
            await model.load()
            if NextUp.isDemo { Demo.begin(model) }
        }
        // Opened by a link, it already has a window, and that one stays in the background.
        guard !model.isMeetingReady else { return }
        if model.settings.hasSeenWelcome { showWindow() } else { showWelcome() }
    }

    /// The person may come back from System Settings, or with other headphones on.
    func applicationDidBecomeActive(_ notification: Notification) {
        model.refreshMicrophones()
        guard !NextUp.isDemo, model.recorder.state == .failed(.microphoneRefused), MicrophonePermission.state == .allowed else { return }
        model.recorder.dismissFailure()
    }

    func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows: Bool) -> Bool {
        if !hasVisibleWindows { showWindow() }
        return true
    }

    /// The call itself opens at the same moment, in the browser or another app. The window must not
    /// cover it, so it opens behind the app in front, and the menu bar icon says that it is there.
    func application(_ application: NSApplication, open urls: [URL]) {
        guard let link = urls.lazy.compactMap(MeetingLink.init).first, !model.recorder.isBusy else { return }
        model.announceMeeting(title: link.title)
        if model.settings.hasSeenWelcome { makeWindow().showBehind() } else { makeWelcome().window.orderFront(nil) }
    }

    func applicationShouldTerminate(_ sender: NSApplication) -> NSApplication.TerminateReply {
        guard model.recorder.isBusy else { return mayLoseChanges() ? .terminateNow : .terminateCancel }
        let canFinish = model.recorder.speech == .ready
        let question = NSAlert()
        question.messageText = "Stop recording and quit?"
        question.informativeText = canFinish ? "MeetingLens writes down the last words and saves the meeting first."
            : "The speech model is not ready yet. What was said and is not written down so far would be lost."
        question.addButton(withTitle: "Stop and quit")
        question.addButton(withTitle: "Keep recording")
        guard question.runModal() == .alertFirstButtonReturn else { return .terminateCancel }
        Task {
            await model.session.stop(waits: canFinish)
            sender.reply(toApplicationShouldTerminate: mayLoseChanges())
        }
        return .terminateLater
    }

    /// Saves everything. Asks only when that does not work.
    private func mayLoseChanges() -> Bool {
        guard !model.saveBeforeQuitting() else { return true }
        let question = NSAlert()
        question.messageText = "Quit without saving the last changes?"
        question.informativeText = model.library.saveProblem ?? "They could not be written to disk."
        question.addButton(withTitle: "Keep MeetingLens open")
        question.addButton(withTitle: "Quit anyway")
        return question.runModal() == .alertSecondButtonReturn
    }

    #if DEBUG
    private func takePictures() {
        Task {
            await DemoShots.run(shortcut)
            NSApp.terminate(nil)
        }
    }
    #endif

    // MARK: Windows

    private func showWindow() {
        makeWindow().show()
    }

    private func makeWindow() -> MainWindow {
        let window = window ?? MainWindow(model, remembersPlace: !NextUp.isDemo)
        self.window = window
        return window
    }

    private func showSettings() {
        let settings = settings ?? HostWindow(title: "Settings") { SettingsView(model: model, shortcut: shortcut) }
        self.settings = settings
        settings.show()
    }

    private func showWelcome() {
        makeWelcome().show()
    }

    private func makeWelcome() -> HostWindow {
        let welcome = welcome ?? HostWindow(title: "Welcome") {
            Welcome(permissions: Permissions(isDemo: NextUp.isDemo)) { [weak self] in
                self?.model.settings.hasSeenWelcome = true
                self?.welcome?.close()
                self?.welcome = nil
                self?.showWindow()
            }
        }
        self.welcome = welcome
        return welcome
    }
}
