import CoreAudio
import Foundation

/// What the person says: the microphone they chose while it is connected, otherwise the one that
/// macOS uses.
struct MicrophoneSource: AudioSource {
    private let source: SteadySource

    init(chosen: String?) {
        source = SteadySource { try OpenMicrophone(chosen, onSound: $0) }
    }

    func start() async throws -> AsyncStream<AudioEvent> {
        guard await MicrophonePermission.request() else { throw RecordingError.microphoneRefused }
        return try await source.start()
    }

    func stop() async { await source.stop() }
}

private struct OpenMicrophone: OpenDevice {
    private let chosen: String?
    private let reader: DeviceReader

    init(_ chosen: String?, onSound: @escaping @Sendable (Sound) -> Void) throws {
        guard let device = Self.device(chosen) else { throw RecordingError.noMicrophone }
        self.chosen = chosen
        reader = try DeviceReader(device, onSound: onSound)
    }

    var isCurrent: Bool {
        guard let device = Self.device(chosen), device.id == reader.device.id else { return false }
        return (try? device.nominalSampleRate) == reader.rate
    }

    let shouldDeliver = true
    let isAllowed = true

    func close() { reader.close() }

    private static func device(_ chosen: String?) -> AudioHardwareDevice? {
        if let chosen, let device = try? AudioHardwareSystem.shared.device(forUID: chosen), (try? device.isAlive) == true { return device }
        return try? AudioHardwareSystem.shared.defaultInputDevice
    }
}

/// A microphone to choose from.
struct Microphone: Identifiable, Equatable, Sendable {
    /// Stays the same when it is connected again.
    let id: String
    let name: String

    static func all() -> [Microphone] {
        let devices = (try? AudioHardwareSystem.shared.devices) ?? []
        return devices.compactMap { device in
            guard (try? device.canBeDefaultInputDevice) == true, (try? device.isHidden) != true, let id = try? device.uid, let name = try? device.name else { return nil }
            return Microphone(id: id, name: name)
        }
    }
}
