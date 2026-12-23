import Foundation

extension AppModel.Parts {
    /// The real thing: this Mac's microphone, sound, files, keychain and settings.
    @MainActor static var real: Self {
        let settings = AppSettings(defaults: .standard, standardMaker: AppleAvailability.current(for: Locale.current.identifier) == .ready ? .apple : .highlights)
        let keys = Keychain()
        return Self(
            settings: settings,
            plan: Plan(license: LicenseStore(product: .meetingLens), settings: settings),
            keys: keys,
            store: MeetingStore(folder: MeetingStore.standardFolder),
            recorder: Recorder(engine: { AppleSpeech(language: settings.language) }, source: { $0.realSource(microphone: settings.microphone) }),
            model: { try ModelChoice.model(for: $0, settings: settings, keys: keys) },
            apple: AppleAvailability.current,
            languages: SpeechLanguage.all,
            microphones: Microphone.all
        )
    }
}

extension Speaker {
    /// Where the voice of this side comes from on this Mac.
    func realSource(microphone: String?) -> any AudioSource {
        switch self {
        case .you: MicrophoneSource(chosen: microphone)
        case .others: SystemAudioSource()
        }
    }
}
