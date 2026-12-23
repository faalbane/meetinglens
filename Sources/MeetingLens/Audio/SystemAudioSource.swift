import CoreAudio
import Foundation

/// What the other people say: everything the other apps on this Mac play. This hears sound only. It
/// never sees the screen and needs no permission to record it.
struct SystemAudioSource: AudioSource {
    private let source = SteadySource { try OpenTap(onSound: $0) }

    func start() async throws -> AsyncStream<AudioEvent> { try await source.start() }
    func stop() async { await source.stop() }
}

/// A Core Audio tap on all other apps, inside a private device so that it can be read like a microphone.
struct OpenTap: OpenDevice {
    let isAllowed: Bool
    private let tap: AudioHardwareTap
    private let device: AudioHardwareAggregateDevice
    private let reader: DeviceReader
    private let output: AudioObjectID?

    init(onSound: @escaping @Sendable (Sound) -> Void) throws {
        let system = AudioHardwareSystem.shared
        let own = (try? system.process(for: getpid()))?.map { [$0.id] } ?? []
        let description = CATapDescription(monoGlobalTapButExcludeProcesses: own)
        description.name = "MeetingLens"
        description.isPrivate = true
        description.muteBehavior = .unmuted
        guard let tap = try system.makeProcessTap(description: description) else { throw CocoaError(.featureUnsupported) }
        do {
            let settings: [String: Any] = [
                kAudioAggregateDeviceNameKey: "MeetingLens",
                kAudioAggregateDeviceUIDKey: UUID().uuidString,
                kAudioAggregateDeviceIsPrivateKey: true,
                kAudioAggregateDeviceTapAutoStartKey: false,
                kAudioAggregateDeviceTapListKey: [[kAudioSubTapUIDKey: description.uuid.uuidString, kAudioSubTapDriftCompensationKey: true]],
            ]
            guard let device = try system.makeAggregateDevice(description: settings) else { throw CocoaError(.featureUnsupported) }
            do {
                reader = try DeviceReader(device, onSound: onSound)
            } catch {
                try? system.destroyAggregateDevice(device)
                throw error
            }
            self.device = device
        } catch {
            try? system.destroyProcessTap(tap)
            throw error
        }
        self.tap = tap
        output = (try? system.defaultOutputDevice)?.id
        isAllowed = Self.isAllowed(tap)
    }

    /// Permission may be given while a refused tap is open. One that works is better left alone.
    var isCurrent: Bool {
        (try? AudioHardwareSystem.shared.defaultOutputDevice)?.id == output && (try? device.nominalSampleRate) == reader.rate
            && (isAllowed || !Self.isAllowed(tap))
    }

    /// While no app plays anything there is nothing to pass on.
    var shouldDeliver: Bool {
        let processes = (try? AudioHardwareSystem.shared.processes) ?? []
        return processes.contains { (try? $0.isRunningOutput) == true && (try? $0.pid) != getpid() }
    }

    func close() {
        reader.close()
        try? AudioHardwareSystem.shared.destroyAggregateDevice(device)
        try? AudioHardwareSystem.shared.destroyProcessTap(tap)
    }

    /// macOS has no question for this. But it refuses changes to a tap that may not listen, even ones
    /// that change nothing.
    private static func isAllowed(_ tap: AudioHardwareTap) -> Bool {
        (try? tap.setDescription(tap.description)) != nil
    }
}
