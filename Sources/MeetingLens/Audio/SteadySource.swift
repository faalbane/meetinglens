import Foundation
import Synchronization

/// Keeps listening for as long as a recording runs. AirPods connect, a cable is pulled, the Mac
/// sleeps: twice a second this checks that the device is still the right one and still delivers,
/// and opens it again if not.
actor SteadySource: AudioSource {
    typealias Opener = @Sendable (_ onSound: @escaping @Sendable (Sound) -> Void) throws -> any OpenDevice

    /// A device that delivers nothing for this long has stopped working.
    private static let patience: TimeInterval = 3
    private static let shortestWait: TimeInterval = 1
    private static let longestWait: TimeInterval = 30

    /// Core Audio can block, so everything in here happens on a queue of its own.
    private let queue = DispatchSerialQueue(label: "co.nextuptechnologies.meetinglens.devices")
    nonisolated var unownedExecutor: UnownedSerialExecutor { queue.asUnownedSerialExecutor() }

    private let open: Opener
    private let interval: Duration
    private let uptime: @Sendable () -> TimeInterval
    private let events: AsyncStream<AudioEvent>
    private let output: AsyncStream<AudioEvent>.Continuation
    private var device: (any OpenDevice)?
    private var checking: Task<Void, Never>?
    private var isStopped = false
    /// When sound arrived last.
    private let lastSound = LastSound()
    private var opened: TimeInterval = 0
    private var nextTry: TimeInterval = 0
    private var wait = shortestWait

    init(interval: Duration = .milliseconds(500), uptime: @escaping @Sendable () -> TimeInterval = { ProcessInfo.processInfo.systemUptime },
         open: @escaping Opener) {
        self.interval = interval
        self.uptime = uptime
        self.open = open
        (events, output) = AsyncStream.makeStream()
    }

    func start() throws -> AsyncStream<AudioEvent> {
        try openDevice()
        let interval = interval
        checking = Task { [weak self] in
            while !Task.isCancelled {
                try? await Task.sleep(for: interval)
                await self?.check()
            }
        }
        return events
    }

    func stop() {
        isStopped = true
        checking?.cancel()
        device?.close()
        device = nil
        output.finish()
    }

    func check() {
        guard !isStopped else { return }
        let now = uptime()
        if let device, device.isCurrent, !(now - max(lastSound.time, opened) > Self.patience && device.shouldDeliver) {
            if lastSound.time > opened { (wait, nextTry) = (Self.shortestWait, 0) }
            return
        }
        guard now >= nextTry else { return }
        nextTry = now + wait
        wait = min(wait * 2, Self.longestWait)
        device?.close()
        device = nil
        do {
            try openDevice()
        } catch {
            output.yield(.lost(error.localizedDescription))
        }
    }

    private func openDevice() throws {
        let device = try open { [output, lastSound] sound in
            lastSound.time = sound.start + sound.duration
            output.yield(.sound(sound))
        }
        self.device = device
        opened = uptime()
        if !device.isAllowed { output.yield(.refused) }
    }
}

/// Written by the queue that hears, read by the one that checks.
private final class LastSound: Sendable {
    private let value = Mutex<TimeInterval>(0)

    var time: TimeInterval {
        get { value.withLock { $0 } }
        set { value.withLock { $0 = newValue } }
    }
}
