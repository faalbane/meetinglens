import AppKit

/// Puts the parts of the app together and holds what the main window shows.
@MainActor @Observable
final class AppModel {
    /// What the app is made of. The demo brings its own.
    struct Parts {
        let settings: AppSettings
        let plan: Plan
        let keys: any KeyStore
        let store: MeetingStore
        let recorder: Recorder
        let model: @MainActor (String) throws -> any TextModel
        /// Whether Apple Intelligence can be used for a language.
        let apple: @MainActor (String) -> AppleAvailability
        let languages: @Sendable () async -> [SpeechLanguage]
        let microphones: () -> [Microphone]
    }

    enum Page: String, CaseIterable, Identifiable {
        case notes = "Notes", transcript = "Transcript"
        var id: String { rawValue }
    }

    enum Sheet: String, Identifiable {
        case consent, offer
        var id: String { rawValue }
    }

    /// What is typed before the recording starts.
    struct Draft: Equatable {
        var title = ""
        var notes = ""
    }

    let settings: AppSettings
    let plan: Plan
    let library: Library
    let session: RecordingSession
    let desk: NotesDesk
    let sync: FolderSync
    let apple: @MainActor (String) -> AppleAvailability
    /// Looks into the keychain, so only once it is needed.
    @ObservationIgnored private(set) lazy var service = ServiceSetup(settings: settings, keys: keys)

    /// A link has announced a meeting, and the person has not seen it in the window yet.
    private(set) var isMeetingReady = false
    /// Nil shows the page for a new meeting.
    var selection: Meeting.ID?
    var page = Page.notes
    var search = ""
    /// The search field has the keyboard.
    var isSearching = false
    var draft = Draft()
    var sheet: Sheet?
    /// The place in the transcript that was asked for.
    var moment: TimeInterval?
    /// The card with questions and answers is open.
    var showsAnswers = false
    /// The meeting that is about to be deleted, once the person agrees.
    var deleting: Meeting?
    var problem: String?
    /// Somebody can see the window. While nobody can, nothing in it has to move.
    var isWindowVisible = false
    /// The finished meeting in the window. Nil while it shows the page for a recording.
    var shownMeeting: Meeting? { selection == session.meeting ? nil : library[selection] }
    private(set) var languages: [SpeechLanguage] = []
    private(set) var microphones: [Microphone] = []

    /// Bring the window to the front, the settings, and so on. Set by the app delegate.
    @ObservationIgnored var showWindow: () -> Void = {}
    @ObservationIgnored var showSettings: () -> Void = {}

    @ObservationIgnored private var forgetting: Task<Void, Never>?

    private let keys: any KeyStore
    private let findLanguages: @Sendable () async -> [SpeechLanguage]
    private let findMicrophones: () -> [Microphone]

    var recorder: Recorder { session.recorder }

    init(_ parts: Parts) {
        settings = parts.settings
        plan = parts.plan
        keys = parts.keys
        apple = parts.apple
        findLanguages = parts.languages
        findMicrophones = parts.microphones
        library = Library(store: parts.store)
        session = RecordingSession(recorder: parts.recorder, library: library)
        desk = NotesDesk(library: library, access: { [plan] in plan.access }, model: parts.model)
        sync = FolderSync(library: library) { [plan, settings] in plan.access.allowsFolder ? settings.folder : nil }

        library.onChange = sync.meetingChanged
        desk.onOffer = { [weak self] in self?.offerPro() }
        desk.onAIUsed = plan.countAIUse
        session.onBegin = { [weak self] in self?.recordingBegan($0) }
        session.onFinish = { [weak self] in self?.recordingEnded($0) }
    }

    func load() async {
        do {
            try await library.load()
        } catch {
            problem = "Your meetings could not be read. \(error.localizedDescription)"
        }
        deleteOldMeetings()
        refreshMicrophones()
        languages = await findLanguages()
        if !languages.contains(where: { $0.id == settings.language }), let first = languages.first { settings.language = first.id }
    }

    func refreshMicrophones() {
        let found = findMicrophones()
        if microphones != found { microphones = found }
    }

    // MARK: Recording

    func newMeeting(title: String = "") {
        if !title.isEmpty { draft.title = title }
        selection = nil
    }

    /// Gets a meeting ready that is about to begin, because a link said so. Any website can open such a
    /// link, so recording it is up to the person. What was announced in the morning is forgotten after
    /// a while: it would be the wrong title for the next recording.
    func announceMeeting(title: String, for time: Duration = .seconds(3600)) {
        guard !recorder.isBusy else { return }
        newMeeting(title: title)
        isMeetingReady = true
        forgetting?.cancel()
        forgetting = Task { [weak self] in
            try? await Task.sleep(for: time)
            guard !Task.isCancelled, let self else { return }
            if draft.title == title { draft.title = "" }
            isMeetingReady = false
        }
    }

    func windowWasSeen() {
        isMeetingReady = false
    }

    func startRecording(_ speakers: Set<Speaker> = Set(Speaker.allCases)) {
        guard !recorder.isBusy else { return }
        selection = nil
        guard settings.hasSeenConsent else {
            showWindow()
            sheet = .consent
            return
        }
        let meeting = Meeting(started: .now, language: settings.language)
        Task {
            await session.start(meeting, speakers: speakers)
            // It may have been started with the shortcut, with the window out of sight.
            if case .failed = recorder.state { showWindow() }
        }
    }

    func togglePause() {
        if recorder.state == .paused { Task { await recorder.resume() } } else { recorder.pause() }
    }

    func stopRecording() {
        Task { await session.stop() }
    }

    /// For the shortcut, which works in every app and should not pull the person out of the one they use.
    func toggleRecording() {
        if recorder.isBusy { stopRecording() } else { startRecording() }
    }

    private func recordingBegan(_ id: Meeting.ID) {
        library.update(id) {
            $0.title = draft.title
            $0.ownNotes = draft.notes
        }
        draft = Draft()
        isMeetingReady = false
        selection = id
    }

    private func recordingEnded(_ id: Meeting.ID) {
        guard library[id]?.hasWords == true else { return }
        if settings.makesNotesByItself {
            if selection == id { page = .notes }
            makeNotes(for: id)
        } else if selection == id {
            page = .transcript
        }
    }

    // MARK: Meetings

    func makeNotes(for id: Meeting.ID) {
        page = .notes
        if settings.maker == .highlights { desk.makeHighlights(for: id) } else { desk.makeNotes(for: id) }
    }

    /// Shows where something was said.
    func show(_ time: TimeInterval) {
        page = .transcript
        moment = time
    }

    func delete(_ meeting: Meeting) {
        do {
            desk.cancel(meeting.id)
            try library.delete([meeting.id])
            if selection == meeting.id { selection = nil }
        } catch {
            problem = "The meeting could not be moved to the Trash. \(error.localizedDescription)"
        }
    }

    private func deleteOldMeetings() {
        let old = settings.retention.expired(library.meetings, now: .now)
        guard !old.isEmpty else { return }
        do {
            try library.delete(old)
            if let selection, old.contains(selection) { self.selection = nil }
        } catch {
            problem = "Old meetings could not be moved to the Trash. \(error.localizedDescription)"
        }
    }

    func keepMeetings(_ retention: Retention) {
        settings.retention = retention
        deleteOldMeetings()
    }

    func saveCopies(in folder: URL?) {
        settings.folder = folder
        sync.saveAll()
    }

    func offerPro() {
        showWindow()
        sheet = .offer
    }

    /// Puts everything on disk. False when something could not be saved.
    func saveBeforeQuitting() -> Bool {
        sync.flush()
        return library.flush()
    }
}
