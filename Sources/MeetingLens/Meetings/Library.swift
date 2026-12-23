import Foundation

/// All meetings, newest first. Every change goes through here and is on disk within a second.
@MainActor @Observable
final class Library {
    private(set) var meetings: [Meeting] = []
    /// Files that could not be read.
    private(set) var unreadable: [URL] = []
    private(set) var isLoaded = false
    /// Why the last changes are not on disk yet. Saving is tried again until it works.
    private(set) var saveProblem: String?

    /// Called with the meeting before and after a change.
    @ObservationIgnored var onChange: (_ old: Meeting?, _ new: Meeting) -> Void = { _, _ in }

    private let store: MeetingStore
    private let delay: Duration
    private let retryPause: Duration
    /// One at a time, so that an older version never overwrites a newer one.
    private let writer = DispatchQueue(label: "co.nextuptechnologies.meetinglens.files", qos: .userInitiated)
    @ObservationIgnored private var names: [Meeting.ID: String] = [:]
    /// Changed since they were last known to be on disk.
    @ObservationIgnored private var unsaved: Set<Meeting.ID> = []
    @ObservationIgnored private var saving: Task<Void, Never>?

    init(store: MeetingStore, delay: Duration = .milliseconds(600), retryPause: Duration = .seconds(10)) {
        self.store = store
        self.delay = delay
        self.retryPause = retryPause
    }

    subscript(id: Meeting.ID?) -> Meeting? { meetings.first { $0.id == id } }

    /// Reads the folder. Meetings that were being recorded when the app went away are marked as cut off.
    func load() async throws {
        let contents = try await store.load()
        for (name, var meeting) in contents.meetings.sorted(by: { $0.key < $1.key }) where names[meeting.id] == nil {
            if meeting.status == .recording {
                meeting.status = .cutOff
                meeting.length = max(meeting.length, meeting.segments.last?.end ?? 0)
            }
            names[meeting.id] = name
            meetings.append(meeting)
        }
        meetings.sort { $0.started > $1.started }
        unreadable = contents.unreadable.sorted().map(store.file)
        isLoaded = true
    }

    func add(_ meeting: Meeting) {
        names[meeting.id] = MeetingStore.name(for: meeting)
        let place = meetings.firstIndex { $0.started <= meeting.started } ?? meetings.endIndex
        meetings.insert(meeting, at: place)
        saveSoon(meeting.id)
        onChange(nil, meeting)
    }

    func update(_ id: Meeting.ID, _ change: (inout Meeting) -> Void) {
        guard let index = meetings.firstIndex(where: { $0.id == id }) else { return }
        let old = meetings[index]
        var new = old
        change(&new)
        guard new != old else { return }
        meetings[index] = new
        saveSoon(id)
        onChange(old, new)
    }

    /// Moves the files to the Trash.
    func delete(_ ids: Set<Meeting.ID>) throws {
        // What was never written cannot be taken out of the Trash again.
        flush()
        for id in ids {
            guard let name = names[id] else { continue }
            try writer.sync { try store.delete(name) }
            names[id] = nil
            meetings.removeAll { $0.id == id }
        }
    }

    /// Forgets a meeting for good. Only for ones with nothing in them.
    func discard(_ id: Meeting.ID) {
        guard let name = names[id], let index = meetings.firstIndex(where: { $0.id == id }), meetings[index].isEmpty else { return }
        writer.sync { try? FileManager.default.removeItem(at: store.file(name)) }
        meetings.remove(at: index)
        names[id] = nil
        unsaved.remove(id)
    }

    /// Writes everything that is not on disk yet, right now. For quitting.
    @discardableResult
    func flush() -> Bool {
        let changes = changes
        finish(changes, writer.sync { Self.write(changes, to: store) })
        return unsaved.isEmpty
    }

    // MARK: Saving

    private struct Change: Sendable {
        let meeting: Meeting
        let name: String
    }

    private func saveSoon(_ id: Meeting.ID) {
        unsaved.insert(id)
        if saving == nil { save(after: delay) }
    }

    private func save(after delay: Duration) {
        saving = Task {
            try? await Task.sleep(for: delay)
            let changes = changes
            let failures = await withCheckedContinuation { done in
                writer.async { [store] in done.resume(returning: Self.write(changes, to: store)) }
            }
            saving = nil
            finish(changes, failures)
        }
    }

    private var changes: [Change] {
        meetings.filter { unsaved.contains($0.id) }.compactMap { meeting in
            names[meeting.id].map { Change(meeting: meeting, name: $0) }
        }
    }

    private func finish(_ changes: [Change], _ failures: [Meeting.ID: String]) {
        for change in changes where failures[change.meeting.id] == nil && self[change.meeting.id] == change.meeting {
            unsaved.remove(change.meeting.id)
        }
        if saveProblem != failures.values.first { saveProblem = failures.values.first }
        if !unsaved.isEmpty, saving == nil { save(after: failures.isEmpty ? delay : retryPause) }
    }

    /// Returns what went wrong, by meeting.
    private nonisolated static func write(_ changes: [Change], to store: MeetingStore) -> [Meeting.ID: String] {
        var failures: [Meeting.ID: String] = [:]
        for change in changes {
            do {
                try store.save(change.meeting, as: change.name)
            } catch {
                failures[change.meeting.id] = error.localizedDescription
            }
        }
        return failures
    }
}
