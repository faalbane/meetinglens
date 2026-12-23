import AVFoundation

/// Whether the app may use the microphone.
enum MicrophonePermission {
    enum State { case notAsked, allowed, refused }

    static var state: State {
        switch AVCaptureDevice.authorizationStatus(for: .audio) {
        case .notDetermined: .notAsked
        case .authorized: .allowed
        default: .refused
        }
    }

    /// Asks the person, if nobody has asked before.
    static func request() async -> Bool { await AVCaptureDevice.requestAccess(for: .audio) }
}

/// Whether the app may hear the other apps. macOS only tells while something is listening, so this
/// listens for a moment and throws away what it hears.
enum SystemAudioPermission {
    /// The first time, macOS asks the person.
    static func request() async -> Bool {
        await withCheckedContinuation { answer in
            DispatchQueue(label: "co.nextuptechnologies.meetinglens.permission").async {
                let tap = try? OpenTap { _ in }
                answer.resume(returning: tap?.isAllowed ?? false)
                tap?.close()
            }
        }
    }
}

/// Pages of System Settings.
enum SettingsPage {
    static let microphone = page("Privacy_Microphone")
    static let systemAudio = page("Privacy_AudioCapture")

    private static func page(_ name: String) -> URL {
        URL(string: "x-apple.systempreferences:com.apple.settings.PrivacySecurity.extension?\(name)")!
    }
}
