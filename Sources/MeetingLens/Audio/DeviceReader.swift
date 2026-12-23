import AVFAudio
import CoreAudio

/// Reads the input of a Core Audio device and passes it on in pieces.
final class DeviceReader: @unchecked Sendable {
    let device: AudioHardwareDevice
    /// The sample rate when it was opened. The device has to be opened again after a change.
    let rate: Double
    private let procedure: AudioDeviceIOProcID

    /// Blocks for as long as macOS asks the person for permission.
    init(_ device: AudioHardwareDevice, onSound: @escaping @Sendable (Sound) -> Void) throws {
        self.device = device
        rate = try device.nominalSampleRate
        let pieces = PieceMaker(rate: rate, onPiece: onSound)
        let queue = DispatchQueue(label: "co.nextuptechnologies.meetinglens.sound", qos: .userInteractive)
        var created: AudioDeviceIOProcID?
        let status = AudioDeviceCreateIOProcIDWithBlock(&created, device.id, queue) { _, input, time, _, _ in
            let heard = time.pointee.mFlags.contains(.hostTimeValid) ? time.pointee.mHostTime : mach_absolute_time()
            pieces.add(input, heardAt: AVAudioTime.seconds(forHostTime: heard))
        }
        guard status == noErr, let created else { throw NSError(domain: NSOSStatusErrorDomain, code: Int(status)) }
        procedure = created
        do {
            try device.start(IOProcID: created)
        } catch {
            AudioDeviceDestroyIOProcID(device.id, created)
            throw error
        }
    }

    func close() {
        try? device.stop(IOProcID: procedure)
        AudioDeviceDestroyIOProcID(device.id, procedure)
    }
}
