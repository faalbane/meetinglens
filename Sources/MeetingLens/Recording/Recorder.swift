import Foundation

/// Records one meeting at a time: opens both sides, keeps the transcript, and closes everything again.
@MainActor @Observable
final class Recorder {
    enum State: Equatable {
        case idle
        case preparing
        case recording
        case paused
        /// Writing down the last words.
        case finishing
        case failed(RecordingError)
    }

    private(set) var state = State.idle
    private(set) var transcript = LiveTranscript()
    private(set) var levels: [Speaker: Level] = [:]
    /// Why one side cannot be heard for now.
    private(set) var troubles: [Speaker: String] = [:]
    /// The Mac has been silent for so long that MeetingLens may not be allowed to hear it.
    private(set) var cannotHearOthers = false
    private(set) var speech = SpeechReadiness.loading
    /// The speech engine had an error and is about to try again.
    private(set) var speechTrouble: String?
    private(set) var clock = MeetingClock()

    /// Called when the first source is open, and again after every pause.
    @ObservationIgnored var onRecording: () -> Void = {}
    /// Called when there is something new to save.
    @ObservationIgnored var onProgress: () -> Void = {}

    private let makeSource: @MainActor (Speaker) -> any AudioSource
    private let makeEngine: @MainActor () -> any SpeechEngine
    private let makeClock: @MainActor () -> MeetingClock
    @ObservationIgnored private var engine: (any SpeechEngine)?
    @ObservationIgnored private var speakers: Set<Speaker> = []
    @ObservationIgnored private var takes: [Take] = []
    @ObservationIgnored private var silence: SilenceWatch?
    @ObservationIgnored private var lastNews = ContinuousClock.now

    /// How long to wait for the last words when the engine has gone quiet.
    private let patience: Duration

    init(patience: Duration = .seconds(30), clock: @escaping @MainActor () -> MeetingClock = { MeetingClock() },
         engine: @escaping @MainActor () -> any SpeechEngine, source: @escaping @MainActor (Speaker) -> any AudioSource) {
        self.patience = patience
        makeClock = clock
        makeEngine = engine
        makeSource = source
    }

    /// True from the first sound until the last word is written down.
    var isBusy: Bool {
        switch state {
        case .idle, .failed: false
        case .preparing, .recording, .paused, .finishing: true
        }
    }

    func start(_ speakers: Set<Speaker> = Set(Speaker.allCases)) async {
        guard !isBusy else { return }
        self.speakers = speakers
        transcript = LiveTranscript()
        silence = speakers.contains(.others) ? SilenceWatch() : nil
        cannotHearOthers = false
        speech = .loading
        speechTrouble = nil
        clock = makeClock()
        let engine = makeEngine()
        self.engine = engine
        engine.prepare { readiness in
            Task { @MainActor [weak self] in self?.speechBecame(readiness) }
        }
        if let error = await open() {
            engine.close()
            state = .failed(error)
        }
    }

    func pause() {
        guard state == .recording else { return }
        state = .paused
        closeTake()
        onProgress()
    }

    func resume() async {
        guard state == .paused else { return }
        if let error = await open() {
            state = .paused
            troubles[.you] = error.localizedDescription
        }
    }

    /// `waits`: until every word is written down, even when the language still has to be downloaded.
    func stop(waits: Bool = true) async {
        guard isBusy, state != .finishing else { return }
        state = .finishing
        closeTake()
        if !waits { stopWaiting() }
        await finishWriting()
        transcript.settle()
        takes = []
        engine?.close()
        engine = nil
        state = .idle
        onProgress()
    }

    /// Finishes without the words that are not written down yet.
    func stopWaiting() {
        guard state == .finishing else { return }
        takes.flatMap(\.writing).forEach { $0.cancel() }
    }

    func dismissFailure() {
        if case .failed = state { state = .idle }
    }

    /// For a meeting in a room, where the Mac plays nothing.
    func stopWatchingForSilence() {
        silence = nil
        cannotHearOthers = false
    }

    /// Opens what was asked for. Returns the reason when nothing can be recorded.
    private func open() async -> RecordingError? {
        guard let engine else { return nil }
        state = .preparing
        troubles = [:]
        let take = Take { [weak self] in self?.handle($0) }
        takes.append(take)
        for speaker in Speaker.allCases where speakers.contains(speaker) {
            let source = makeSource(speaker)
            let channel = Channel(speaker: speaker, engine: engine, clock: clock, report: take.report)
            take.sources.append(source)
            do {
                let events = try await source.start()
                // Asking for permission can take a while, and Pause or Stop may have been pressed meanwhile.
                guard !take.isClosed else {
                    await source.stop()
                    return nil
                }
                // Before the first sound is looked at, or it would not know its place in the meeting.
                clock.start()
                take.writing.append(Task { await channel.run(events) })
                if state != .recording {
                    state = .recording
                    onRecording()
                }
            } catch {
                guard !take.isClosed else { return nil }
                let problem = error as? RecordingError ?? .cannotHearMac(error.localizedDescription)
                guard state == .recording else {
                    closeTake()
                    return problem
                }
                troubles[speaker] = problem.localizedDescription
            }
        }
        return nil
    }

    private func closeTake() {
        clock.pause()
        levels = [:]
        guard let take = takes.last, !take.isClosed else { return }
        take.close()
    }

    /// Waits for the last words, but not for ever when the engine has gone quiet. As long as the
    /// language is still on its way there is no limit: giving up would lose everything that was said.
    private func finishWriting() async {
        lastNews = .now
        let watch = Task {
            while !Task.isCancelled {
                if speech != .ready { lastNews = .now }
                try? await Task.sleep(until: lastNews + patience)
                if speech == .ready, lastNews + patience <= .now { return stopWaiting() }
            }
        }
        for task in takes.flatMap(\.writing) { await task.value }
        watch.cancel()
        for take in takes { await take.readTheRest() }
    }

    private func speechBecame(_ readiness: SpeechReadiness) {
        speech = readiness
        lastNews = .now
    }

    private func handle(_ event: Channel.Event) {
        lastNews = .now
        switch event {
        case .level(let speaker, let level):
            if state == .recording, levels[speaker] != level { levels[speaker] = level }
            if troubles[speaker] != nil { troubles[speaker] = nil }
            if speaker == .others { silence?.othersPlayed(level) }
            let isSuspicious = silence?.isSuspicious(after: clock.elapsed) ?? false
            if cannotHearOthers != isSuspicious { cannotHearOthers = isSuspicious }
        case .lost(let speaker, let reason):
            troubles[speaker] = reason
            levels[speaker] = nil
        case .refused(let speaker):
            if speaker == .others { silence?.wasRefused() }
        case .stuck(let reason):
            speechTrouble = reason
        case .phrase(let phrase):
            if speechTrouble != nil { speechTrouble = nil }
            if phrase.speaker == .you, phrase.hasWords { silence?.youSpoke() }
            transcript.add(phrase)
            if phrase.isFinal { onProgress() }
        }
    }
}
