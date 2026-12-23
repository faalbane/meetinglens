#if DEBUG
import AppKit

/// Opens everything there is to see in turn and takes pictures of it, in light and then in dark.
@MainActor
struct DemoShots {
    let isDark: Bool
    let shortcut: RecordingShortcut

    static func run(_ shortcut: RecordingShortcut) async {
        for isDark in [false, true] {
            NSApp.appearance = NSAppearance(named: isDark ? .darkAqua : .aqua)
            let model = AppModel(Demo.parts())
            await model.load()
            let shots = DemoShots(isDark: isDark, shortcut: shortcut)
            await shots.takeMeetings(model)
            await shots.takeRecording(model, "recording") { $0.transcript.segments.count >= 8 && !$0.transcript.speaking.isEmpty }
            await shots.takeOtherWindows(model)
            await shots.takeFirstMeeting()
            let refused = AppModel(Demo.parts("refused", isRefused: true))
            await refused.load()
            await shots.takeRecording(refused, "cannot-hear") { $0.cannotHearOthers && $0.transcript.segments.count >= 2 }
        }
    }

    private func takeMeetings(_ model: AppModel) async {
        let main = MainWindow(model, remembersPlace: false)
        let meetings = model.library.meetings
        model.selection = meetings[0].id
        await take(main.window, "notes")
        model.showsAnswers = true
        await take(main.window, "ask")
        model.showsAnswers = false
        model.show(108)
        await take(main.window, "transcript")
        model.page = .notes
        model.selection = meetings.first { $0.notes?.writer == .highlights }?.id
        await take(main.window, "highlights")
        model.selection = meetings.first { $0.notes == nil }?.id
        await take(main.window, "make-notes")
        model.search = "stop list"
        await take(main.window, "search")
        model.search = "invoice"
        await take(main.window, "no-results")
        model.search = ""
        for sheet in [AppModel.Sheet.consent, .offer] {
            model.sheet = sheet
            await wait { main.window.attachedSheet != nil }
            await take(main.window, sheet.rawValue)
            model.sheet = nil
            await wait { main.window.attachedSheet == nil }
        }
        main.window.close()
    }

    private func takeRecording(_ model: AppModel, _ name: String, until isReady: (Recorder) -> Bool) async {
        let main = MainWindow(model, remembersPlace: false)
        Demo.startRecording(model)
        await wait(90) { isReady(model.recorder) }
        await take(main.window, name)
        await model.session.stop()
        main.window.close()
    }

    private func takeFirstMeeting() async {
        let model = AppModel(Demo.parts("empty", meetings: []))
        await model.load()
        let main = MainWindow(model, remembersPlace: false)
        await take(main.window, "first-meeting")
        main.window.close()
    }

    private func takeOtherWindows(_ model: AppModel) async {
        let welcome = HostWindow(title: "Welcome") { Welcome(permissions: Permissions(isDemo: true)) {} }
        await take(welcome.window, "welcome")
        welcome.close()
        for maker in [AppSettings.Maker.apple, .service] {
            model.settings.maker = maker
            let settings = HostWindow(title: "Settings") { SettingsView(model: model, shortcut: shortcut) }
            await take(settings.window, maker == .apple ? "settings" : "settings-service")
            settings.close()
        }
    }

    private func take(_ window: NSWindow, _ name: String) async {
        // A list with the keyboard shows its selection in the color that this Mac is set to.
        window.makeFirstResponder(nil)
        do {
            try await Shots.save(window, as: "\(name)-\(isDark ? "dark" : "light")", dark: isDark)
        } catch {
            print("\(name): \(error.localizedDescription)")
        }
    }

    private func wait(_ seconds: Int = 5, until isDone: () -> Bool) async {
        for _ in 0..<seconds * 10 where !isDone() { try? await Task.sleep(for: .milliseconds(100)) }
    }
}
#endif
