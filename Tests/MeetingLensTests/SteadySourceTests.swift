import AVFAudio
import Foundation
import Synchronization
import Testing
@testable import MeetingLens

struct SteadySourceTests {
    /// A device whose behavior a test decides.
    private final class FakeDevice: OpenDevice {
        struct State {
            var isCurrent = true
            var shouldDeliver = true
            var isAllowed = true
            var isClosed = false
        }
        private let state = Mutex(State())
        let onSound: @Sendable (Sound) -> Void

        init(_ onSound: @escaping @Sendable (Sound) -> Void) { self.onSound = onSound }

        var isCurrent: Bool { state.withLock { $0.isCurrent } }
        var shouldDeliver: Bool { state.withLock { $0.shouldDeliver } }
        var isAllowed: Bool { state.withLock { $0.isAllowed } }
        var isClosed: Bool { state.withLock { $0.isClosed } }
        func close() { state.withLock { $0.isClosed = true } }
        func change(_ change: @Sendable (inout State) -> Void) { state.withLock { change(&$0) } }
    }

    private final class Lab: Sendable {
        let time = HandClock()
        private let opened = Mutex<[FakeDevice]>([])
        private let isBroken = Mutex(false)

        var devices: [FakeDevice] { opened.withLock { $0 } }
        func setBroken(_ value: Bool) { isBroken.withLock { $0 = value } }

        func source() -> SteadySource {
            SteadySource(interval: .seconds(3600), uptime: { self.time.now }) { onSound in
                if self.isBroken.withLock({ $0 }) { throw RecordingError.noMicrophone }
                let device = FakeDevice(onSound)
                self.opened.withLock { $0.append(device) }
                return device
            }
        }

        func play() { devices.last?.onSound(sound(at: time.now)) }
    }

    @Test func passesOnSoundAndCloses() async throws {
        let lab = Lab(), source = lab.source()
        let events = try await source.start()
        lab.play()
        lab.play()
        await source.stop()
        var heard = 0
        for await event in events { if case .sound = event { heard += 1 } }
        #expect(heard == 2)
        #expect(lab.devices.map(\.isClosed) == [true])
    }

    @Test func aFailureAtTheStartIsReported() async {
        let lab = Lab()
        lab.setBroken(true)
        await #expect(throws: RecordingError.noMicrophone) { try await lab.source().start() }
    }

    @Test func leavesAWorkingDeviceAlone() async throws {
        let lab = Lab(), source = lab.source()
        _ = try await source.start()
        for _ in 0..<20 {
            lab.time.advance(1)
            lab.play()
            await source.check()
        }
        #expect(lab.devices.count == 1)
        await source.stop()
    }

    @Test func followsAChangeOfDeviceAtOnce() async throws {
        let lab = Lab(), source = lab.source()
        _ = try await source.start()
        lab.devices[0].change { $0.isCurrent = false }
        await source.check()
        #expect(lab.devices.map(\.isClosed) == [true, false])
        await source.stop()
        #expect(lab.devices.map(\.isClosed) == [true, true])
    }

    @Test func opensADeviceAgainThatHasGoneSilent() async throws {
        let lab = Lab(), source = lab.source()
        _ = try await source.start()
        lab.play()
        lab.time.advance(2)
        await source.check()
        #expect(lab.devices.count == 1)
        lab.time.advance(2)
        await source.check()
        #expect(lab.devices.count == 2)
        await source.stop()
    }

    @Test func doesNotExpectSoundWhileNothingPlays() async throws {
        let lab = Lab(), source = lab.source()
        _ = try await source.start()
        lab.devices[0].change { $0.shouldDeliver = false }
        lab.time.advance(600)
        await source.check()
        #expect(lab.devices.count == 1)
        await source.stop()
    }

    @Test func keepsTryingButNotTooOften() async throws {
        let lab = Lab(), source = lab.source()
        let events = try await source.start()
        lab.devices[0].change { $0.isCurrent = false }
        lab.setBroken(true)
        for _ in 0..<60 {
            await source.check()
            lab.time.advance(0.5)
        }
        lab.setBroken(false)
        lab.time.advance(30)
        await source.check()
        #expect(lab.devices.count == 2)
        await source.stop()
        var reasons: [String] = []
        for await event in events { if case .lost(let reason) = event { reasons.append(reason) } }
        #expect(reasons.count == 5)
        #expect(reasons.first == "No microphone is connected.")
    }

    @Test func stoppingEndsTheChecks() async throws {
        let lab = Lab(), source = lab.source()
        _ = try await source.start()
        await source.stop()
        lab.time.advance(100)
        await source.check()
        #expect(lab.devices.count == 1)
    }
}

struct PieceMakerTests {
    private final class Heard: @unchecked Sendable { var pieces: [Sound] = [] }

    /// Adds interleaved samples the way a device does.
    private func add(_ samples: [Float], channels: UInt32, to maker: PieceMaker, at time: TimeInterval) {
        var samples = samples
        let size = UInt32(samples.count * MemoryLayout<Float>.size)
        samples.withUnsafeMutableBytes { bytes in
            var list = AudioBufferList(mNumberBuffers: 1, mBuffers: AudioBuffer(mNumberChannels: channels, mDataByteSize: size, mData: bytes.baseAddress))
            maker.add(&list, heardAt: time)
        }
    }

    @Test func mixesChannelsAndCutsPieces() {
        let heard = Heard()
        let maker = PieceMaker(rate: 1000) { heard.pieces.append($0) }
        for index in 0..<5 {
            add((0..<128).map { $0.isMultiple(of: 2) ? 0.2 : 0.6 }, channels: 2, to: maker, at: 7 + Double(index) * 0.064)
        }
        #expect(heard.pieces.count == 3)
        #expect(heard.pieces.allSatisfy { $0.buffer.frameLength == 100 && $0.buffer.format.channelCount == 1 })
        #expect(zip(heard.pieces, [7, 7.1, 7.2]).allSatisfy { abs($0.start - $1) < 0.0001 })
        #expect(heard.pieces.allSatisfy { abs(Level($0).peak - 0.4) < 0.0001 })
    }

    @Test func startsANewPieceAfterAJump() {
        let heard = Heard()
        let maker = PieceMaker(rate: 1000) { heard.pieces.append($0) }
        add([Float](repeating: 0.1, count: 50), channels: 1, to: maker, at: 1)
        add([Float](repeating: 0.1, count: 100), channels: 1, to: maker, at: 5)
        #expect(heard.pieces.map(\.buffer.frameLength) == [50, 100])
        #expect(heard.pieces.map(\.start) == [1, 5])
    }
}
