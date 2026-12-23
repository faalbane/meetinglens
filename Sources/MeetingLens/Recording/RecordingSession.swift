import Foundation

/// The meeting that is being recorded: carries what the recorder hears into the library.
@MainActor @Observable
final class RecordingSession {
    let recorder: Recorder
    /// Set from the first sound until everything is written down.
    private(set) var meeting: Meeting.ID?

    /// Called when the first sound has arrived.
    @ObservationIgnored var onBegin: (Meeting.ID) -> Void = { _ in }
    /// Called when a meeting is complete.
    @ObservationIgnored var onFinish: (Meeting.ID) -> Void = { _ in }

    private let library: Library
    @ObservationIgnored private var prepared: Meeting?
    /// Keeps the Mac awake: nobody touches it while they listen.
    @ObservationIgnored private var activity: (any NSObjectProtocol)?

    init(recorder: Recorder, library: Library) {
        self.recorder = recorder
        self.library = library
        recorder.onRecording = { [weak self] in self?.begin() }
        recorder.onProgress = { [weak self] in self?.save() }
    }

    func start(_ new: Meeting, speakers: Set<Speaker> = Set(Speaker.allCases)) async {
        guard !recorder.isBusy else { return }
        prepared = new
        await recorder.start(speakers)
    }

    func stop(waits: Bool = true) async {
        guard recorder.isBusy else { return }
        await recorder.stop(waits: waits)
        guard let meeting else { return }
        self.meeting = nil
        activity.map(ProcessInfo.processInfo.endActivity)
        activity = nil
        library.update(meeting) { $0.status = .finished }
        if let done = library[meeting], done.isEmpty, done.length < 10 {
            library.discard(meeting)
        } else {
            onFinish(meeting)
        }
    }

    private func begin() {
        guard let new = prepared else { return }
        prepared = nil
        library.add(new)
        meeting = new.id
        activity = ProcessInfo.processInfo.beginActivity(options: [.userInitiated, .idleSystemSleepDisabled], reason: "Recording a meeting")
        onBegin(new.id)
    }

    private func save() {
        guard let meeting else { return }
        library.update(meeting) {
            $0.segments = recorder.transcript.segments
            $0.length = recorder.clock.elapsed.rounded()
        }
    }
}
