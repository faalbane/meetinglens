import AVFAudio
import Testing
@testable import MeetingLens

struct StretchTests {
    @Test func piecesFollowEachOtherDespiteJitter() {
        var stretch = Stretch(start: 10)
        stretch.add(sound())
        #expect(stretch.goesOn(at: 10.35))
        stretch.add(sound())
        #expect(stretch.goesOn(at: 10.15))
    }

    @Test func endsWhereSoundIsMissing() {
        var stretch = Stretch(start: 10)
        for _ in 0..<20 { stretch.add(sound()) }
        #expect(stretch.goesOn(at: 12.4))
        #expect(!stretch.goesOn(at: 12.6))
    }

    @Test func leavesABrokenEngineAloneForAWhile() {
        var stretch = Stretch(start: 10)
        stretch.input.finish()
        stretch.add(sound())
        #expect(stretch.goesOn(at: 14.9))
        #expect(!stretch.goesOn(at: 15))
    }
}

struct SoundConverterTests {
    /// A tone of ten seconds in pieces of a tenth, at the rate of a usual microphone.
    @Test func turnsMicrophoneSoundIntoSpeechSound() {
        let format = AVAudioFormat(standardFormatWithSampleRate: 48_000, channels: 2)!
        var converter = SoundConverter()
        var frames = 0
        var loudest: Int16 = 0
        for piece in 0..<100 {
            let buffer = AVAudioPCMBuffer(pcmFormat: format, frameCapacity: 4800)!
            buffer.frameLength = 4800
            for frame in 0..<4800 {
                let value = sin(Float(piece * 4800 + frame) * 2 * .pi * 440 / 48_000) / 2
                buffer.floatChannelData![0][frame] = value
                buffer.floatChannelData![1][frame] = value
            }
            let result = converter.convert(Sound(buffer: buffer, start: Double(piece)))
            #expect(result?.buffer.format == SoundConverter.speechFormat)
            #expect(result?.start == Double(piece))
            guard let result else { continue }
            frames += Int(result.buffer.frameLength)
            let samples = UnsafeBufferPointer(start: result.buffer.int16ChannelData![0], count: Int(result.buffer.frameLength))
            loudest = max(loudest, samples.max() ?? 0)
        }
        // The last few milliseconds stay in the converter. Nothing may be lost between pieces.
        #expect((159_700...160_000).contains(frames))
        #expect((16_000...16_800).contains(loudest))
    }

    @Test func leavesTheRightFormatAlone() {
        var converter = SoundConverter(to: sound().buffer.format)
        let piece = sound()
        #expect(converter.convert(piece)?.buffer === piece.buffer)
    }
}

struct MeetingClockTests {
    @Test func standsStillDuringAPause() {
        let time = HandClock()
        let clock = time.meetingClock()
        time.advance(5)
        #expect(clock.elapsed == 0)
        clock.start()
        time.advance(10)
        clock.start()
        #expect(clock.elapsed == 10)
        clock.pause()
        clock.pause()
        time.advance(100)
        #expect(clock.elapsed == 10)
        clock.start()
        time.advance(1)
        #expect(clock.elapsed == 11)
    }

    @Test func putsMomentsInTheirPlace() {
        let time = HandClock()
        let clock = time.meetingClock()
        let opened = time.now
        time.advance(0.2)
        clock.start()
        #expect(clock.position(of: opened) == 0)
        time.advance(10)
        #expect(clock.position(of: time.now) == 10)
        clock.pause()
        #expect(clock.position(of: time.now - 1) == 9)
        time.advance(100)
        clock.start()
        #expect(clock.position(of: time.now) == 10)
    }
}

struct SilenceWatchTests {
    private let quiet = Level(sound(peak: 0))
    private let faint = Level(sound(peak: 0.0001))

    @Test func needsSpeechAndTwentySeconds() {
        var watch = SilenceWatch()
        #expect(!watch.isSuspicious(after: 100))
        watch.youSpoke()
        watch.othersPlayed(quiet)
        #expect(!watch.isSuspicious(after: 19))
        #expect(watch.isSuspicious(after: 20))
    }

    @Test func oneSoundFromTheOthersIsProofEnough() {
        var watch = SilenceWatch()
        watch.youSpoke()
        watch.othersPlayed(faint)
        watch.othersPlayed(quiet)
        #expect(!watch.isSuspicious(after: 600))
    }
}

struct LevelTests {
    @Test func silenceIsExactlyZero() {
        #expect(Level(sound(peak: 0)) == .silence)
    }

    @Test func growsWithLoudness() {
        let quiet = Level(sound(peak: 0.01)), loud = Level(sound(peak: 0.5)), full = Level(sound(peak: 1))
        #expect(quiet.peak == 0.01)
        #expect(quiet.loudness > 0 && quiet.loudness < loud.loudness)
        #expect(loud.loudness < 1 && full.loudness == 1)
        #expect(Level(sound(peak: 0.0001)).loudness == 0)
    }
}
