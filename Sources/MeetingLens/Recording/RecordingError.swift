import Foundation

/// Why a recording could not start.
enum RecordingError: LocalizedError, Equatable {
    case microphoneRefused
    case noMicrophone
    /// macOS would not hand over the sound of the other apps.
    case cannotHearMac(String)

    var errorDescription: String? {
        switch self {
        case .microphoneRefused: "MeetingLens may not use the microphone."
        case .noMicrophone: "No microphone is connected."
        case .cannotHearMac(let reason): "MeetingLens cannot hear the other people: \(reason)"
        }
    }
}
