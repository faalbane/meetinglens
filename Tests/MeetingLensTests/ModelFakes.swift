import Foundation
import Synchronization
@testable import MeetingLens

/// Texts that arrive one after the other.
final class Pieces: Sendable {
    private let texts = Mutex<[String]>([])
    var all: [String] { texts.withLock { $0 } }
    func add(_ text: String) { texts.withLock { $0.append(text) } }
}

/// A model that answers what a test tells it to and remembers what it was asked.
final class FakeModel: TextModel {
    let writer = Notes.Writer.appleIntelligence
    let capacity: Int
    private let log = Mutex<[ModelRequest]>([])
    private let makeDraft: @Sendable (ModelRequest) throws -> NotesDraft
    private let makeReply: @Sendable (ModelRequest) throws -> String

    init(capacity: Int = 2000, draft: @escaping @Sendable (ModelRequest) throws -> NotesDraft = { _ in NotesDraft() },
         reply: @escaping @Sendable (ModelRequest) throws -> String = { _ in "" }) {
        self.capacity = capacity
        makeDraft = draft
        makeReply = reply
    }

    var requests: [ModelRequest] { log.withLock { $0 } }

    func draft(_ request: ModelRequest) async throws -> NotesDraft {
        log.withLock { $0.append(request) }
        return try makeDraft(request)
    }

    func reply(_ request: ModelRequest, onText: @escaping @Sendable (String) -> Void) async throws -> String {
        log.withLock { $0.append(request) }
        let reply = try makeReply(request)
        onText(reply)
        return reply
    }
}
