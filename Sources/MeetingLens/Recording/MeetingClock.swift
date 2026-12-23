import Foundation
import Synchronization

/// Seconds recorded so far. It stands still during a pause and while the Mac sleeps.
final class MeetingClock: Sendable {
    /// Seconds this Mac has been awake.
    private let uptime: @Sendable () -> TimeInterval
    private let state = Mutex(State())

    private struct State {
        /// Recorded before the last start.
        var before: TimeInterval = 0
        var started: TimeInterval = 0
        /// Nil while the clock runs.
        var paused: TimeInterval? = 0
    }

    init(uptime: @escaping @Sendable () -> TimeInterval = { ProcessInfo.processInfo.systemUptime }) {
        self.uptime = uptime
    }

    var elapsed: TimeInterval {
        let now = uptime()
        return state.withLock { $0.before + ($0.paused ?? now) - $0.started }
    }

    func start() {
        let now = uptime()
        state.withLock {
            guard let paused = $0.paused else { return }
            $0 = State(before: $0.before + paused - $0.started, started: now, paused: nil)
        }
    }

    func pause() {
        let now = uptime()
        state.withLock { $0.paused = $0.paused ?? now }
    }

    /// Where a moment since the last start belongs in the meeting.
    func position(of moment: TimeInterval) -> TimeInterval {
        state.withLock { $0.before + max(moment - $0.started, 0) }
    }
}
