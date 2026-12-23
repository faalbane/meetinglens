import Foundation

/// Everything that runs between Start or Resume and the next Pause or Stop.
@MainActor
final class Take {
    var sources: [any AudioSource] = []
    /// One task for each side. They end when their last word is written down.
    var writing: [Task<Void, Never>] = []
    let report: @Sendable (Channel.Event) -> Void
    private(set) var isClosed = false
    private let input: AsyncStream<Channel.Event>.Continuation
    private let reading: Task<Void, Never>

    init(handle: @escaping @MainActor (Channel.Event) -> Void) {
        let (events, input) = AsyncStream.makeStream(of: Channel.Event.self)
        self.input = input
        report = { input.yield($0) }
        reading = Task { for await event in events { handle(event) } }
    }

    /// Stops listening. What was heard so far is still written down.
    func close() {
        isClosed = true
        for source in sources {
            Task { await source.stop() }
        }
    }

    /// Returns when everything reported so far has been handled.
    func readTheRest() async {
        input.finish()
        await reading.value
    }
}
