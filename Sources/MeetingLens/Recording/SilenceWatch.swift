import Foundation

/// macOS does not tell an app that it may not hear the other apps: it hands over silence. So when
/// someone talks into the microphone while the Mac has not made a single sound, something is
/// probably wrong. One sound from the others proves that they can be heard.
struct SilenceWatch: Equatable, Sendable {
    static let patience: TimeInterval = 20
    private var hasHeardOthers = false
    private var hasHeardYou = false
    private var isRefused = false

    mutating func othersPlayed(_ level: Level) {
        if level.peak > 0 { hasHeardOthers = true }
    }

    mutating func youSpoke() {
        hasHeardYou = true
    }

    /// macOS has hinted that it will only hand over silence. A sound proves it wrong.
    mutating func wasRefused() {
        isRefused = true
    }

    /// `elapsed` is how long the recording has been running.
    func isSuspicious(after elapsed: TimeInterval) -> Bool {
        !hasHeardOthers && (isRefused || hasHeardYou && elapsed >= Self.patience)
    }
}
