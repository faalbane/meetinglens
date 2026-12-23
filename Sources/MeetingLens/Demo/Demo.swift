import Foundation

/// `--demo` shows invented meetings. It asks for no permission, sends nothing, keeps its files in a
/// temporary folder and its settings in memory. `--pro` shows it with a license, `--recording`
/// starts with a meeting in progress.
@MainActor
enum Demo {
    /// `isRefused`: as if macOS did not let the app hear the other people.
    static func parts(_ name: String = "demo", meetings: [DemoMeeting] = DemoWeek.meetings, isRefused: Bool = false) -> AppModel.Parts {
        let settings = AppSettings(defaults: MemoryDefaults(), standardMaker: .apple)
        settings.hasSeenWelcome = true
        settings.hasSeenConsent = true
        let plan = Plan(license: LicenseStore(product: .meetingLens, defaults: MemoryDefaults()), settings: settings, isDemoOfPro: has("--pro"))
        var talk = DemoTalk()
        return AppModel.Parts(
            settings: settings,
            plan: plan,
            keys: KeysInMemory(),
            store: store(name, meetings.map { $0.meeting(now: .now) }),
            recorder: Recorder(engine: {
                talk = DemoTalk()
                return DemoSpeech(talk: talk)
            }, source: { DemoSource($0, talk: talk, isRefused: isRefused && $0 == .others) }),
            model: { _ in DemoModel() },
            apple: { _ in .ready },
            languages: { ["en_US", "de_DE", "es_ES", "fr_FR", "ja_JP"].map { SpeechLanguage(Locale(identifier: $0), isInstalled: true) } },
            microphones: { [Microphone(id: "headset", name: "Headset")] }
        )
    }

    static func begin(_ model: AppModel) {
        if has("--recording") { startRecording(model) } else { model.selection = model.library.meetings.first?.id }
    }

    static func startRecording(_ model: AppModel) {
        model.draft = AppModel.Draft(title: DemoTalk.title, notes: DemoTalk.ownNotes)
        model.startRecording()
    }

    /// A temporary folder with only these meetings in it.
    private static func store(_ name: String, _ meetings: [Meeting]) -> MeetingStore {
        let folder = FileManager.default.temporaryDirectory.appending(path: "MeetingLens \(name)", directoryHint: .isDirectory)
        try? FileManager.default.removeItem(at: folder)
        let store = MeetingStore(folder: folder) { try FileManager.default.removeItem(at: $0) }
        for meeting in meetings { try? store.save(meeting, as: MeetingStore.name(for: meeting)) }
        return store
    }

    private static func has(_ flag: String) -> Bool { CommandLine.arguments.contains(flag) }
}
