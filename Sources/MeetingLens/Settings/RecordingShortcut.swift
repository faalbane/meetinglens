import Foundation

/// The key combination that starts and stops a recording from any app.
@MainActor @Observable
final class RecordingShortcut {
    /// macOS refused it, most likely because another app has it.
    private(set) var isTaken = false
    @ObservationIgnored private var key: HotKey?
    private let run: @MainActor () -> Void

    init(run: @escaping @MainActor () -> Void) {
        self.run = run
    }

    func use(_ shortcut: Shortcut?) {
        // The old one has to go first, or the same keys would count as taken.
        key = nil
        key = shortcut.flatMap { HotKey($0, action: run) }
        isTaken = shortcut != nil && key == nil
    }
}
