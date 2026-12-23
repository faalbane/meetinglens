import Foundation

/// Keeps a copy of every meeting in the folder the person chose.
@MainActor @Observable
final class FolderSync {
    /// Why the last copy could not be saved.
    private(set) var problem: String?

    private let library: Library
    /// Nil when there is no folder, or no license for it.
    private let folder: @MainActor () -> URL?
    private let delay: Duration
    @ObservationIgnored private var waiting: [Meeting.ID: Task<Void, Never>] = [:]

    init(library: Library, delay: Duration = .seconds(2), folder: @escaping @MainActor () -> URL?) {
        self.library = library
        self.delay = delay
        self.folder = folder
    }

    /// Waits until the person has stopped typing.
    func meetingChanged(_ old: Meeting?, _ new: Meeting) {
        guard folder() != nil, new.status != .recording, !new.isEmpty, old?.withoutCopy != new.withoutCopy else { return }
        waiting[new.id]?.cancel()
        waiting[new.id] = Task {
            try? await Task.sleep(for: delay)
            if !Task.isCancelled { save(new.id) }
        }
    }

    /// Starts over with every meeting, for a new folder.
    func saveAll() {
        guard folder() != nil else { return }
        for meeting in library.meetings where meeting.status != .recording && !meeting.isEmpty {
            library.update(meeting.id) { $0.copy = nil }
            save(meeting.id)
        }
    }

    /// Saves what is still waiting, before the app quits.
    func flush() {
        for id in waiting.keys { save(id) }
    }

    private func save(_ id: Meeting.ID) {
        waiting[id]?.cancel()
        waiting[id] = nil
        guard let folder = folder(), let meeting = library[id] else { return }
        do {
            let copy = try FolderCopy.update(meeting, in: folder)
            library.update(id) { $0.copy = copy }
            problem = nil
        } catch {
            problem = "A copy of \(meeting.displayTitle) could not be saved in \(folder.lastPathComponent). \(error.localizedDescription)"
        }
    }
}

private extension Meeting {
    var withoutCopy: Meeting {
        var meeting = self
        meeting.copy = nil
        return meeting
    }
}
