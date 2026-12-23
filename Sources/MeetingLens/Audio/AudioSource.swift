import AVFAudio

/// Where sound comes from. The rest of the app does not know whether that is a microphone, the
/// other apps on this Mac or a file.
protocol AudioSource: Sendable {
    /// Starts listening. The stream ends when the source is stopped or has nothing more to give.
    func start() async throws -> AsyncStream<AudioEvent>
    func stop() async
}

enum AudioEvent: Sendable {
    case sound(Sound)
    /// Nothing can be heard for now, and why. The source keeps trying.
    case lost(String)
    /// macOS will most likely pass on nothing but silence, because the person has not allowed more.
    case refused
}

/// A piece of sound that nobody changes any more, which is what makes it safe to pass around.
struct Sound: @unchecked Sendable {
    let buffer: AVAudioPCMBuffer
    /// When it was heard, in seconds since this Mac started, sleep not counted.
    let start: TimeInterval

    var duration: TimeInterval { Double(buffer.frameLength) / buffer.format.sampleRate }
}
