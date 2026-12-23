import Foundation
import Network
import Synchronization

/// A web server on this Mac that answers what a test tells it to and remembers what it was asked.
final class TestServer: Sendable {
    struct Reply: Sendable {
        var status = 200
        var headers: [String: String] = [:]
        var body = ""

        static func stream(_ events: String...) -> Reply {
            Reply(headers: ["Content-Type": "text/event-stream"], body: events.map { "data: \($0)\n\n" }.joined())
        }

        static func words(_ words: String..., ending: String = "stop") -> Reply {
            let pieces = words.map { #"{"choices":[{"delta":{"content":"\#($0)"},"finish_reason":null}]}"# }
            let end = #"{"choices":[{"delta":{},"finish_reason":"\#(ending)"}]}"#
            return Reply(body: (pieces + [end, "[DONE]"]).map { "data: \($0)\n\n" }.joined())
        }
    }

    private let listener: NWListener
    private let log = Mutex<[String]>([])
    private let queue = DispatchQueue(label: "TestServer")

    init(_ reply: Reply) async throws {
        let parameters = NWParameters.tcp
        parameters.requiredLocalEndpoint = .hostPort(host: "127.0.0.1", port: .any)
        listener = try NWListener(using: parameters)
        listener.newConnectionHandler = { [weak self] connection in
            guard let self else { return }
            connection.start(queue: queue)
            receive(on: connection, so: Data(), reply)
        }
        let (states, input) = AsyncStream.makeStream(of: NWListener.State.self)
        listener.stateUpdateHandler = { input.yield($0) }
        listener.start(queue: queue)
        for await state in states {
            if case .ready = state { return }
            if case .failed(let error) = state { throw error }
        }
    }

    deinit { listener.cancel() }

    var address: String { "http://127.0.0.1:\(listener.port?.rawValue ?? 0)/v1" }
    /// Everything that was sent, headers included.
    var requests: [String] { log.withLock { $0 } }

    private func receive(on connection: NWConnection, so far: Data, _ reply: Reply) {
        connection.receive(minimumIncompleteLength: 1, maximumLength: 1_000_000) { [weak self] data, _, isDone, error in
            guard let self else { return }
            let all = far + (data ?? Data())
            guard Self.isComplete(all) else {
                if !isDone, error == nil { receive(on: connection, so: all, reply) }
                return
            }
            log.withLock { $0.append(String(decoding: all, as: UTF8.self)) }
            var head = "HTTP/1.1 \(reply.status) Reply\r\nConnection: close\r\n"
            for (name, value) in reply.headers { head += "\(name): \(value)\r\n" }
            connection.send(content: Data((head + "\r\n" + reply.body).utf8), isComplete: true, completion: .contentProcessed { _ in connection.cancel() })
        }
    }

    private static func isComplete(_ data: Data) -> Bool {
        guard let end = data.range(of: Data("\r\n\r\n".utf8)) else { return false }
        let head = String(decoding: data[..<end.lowerBound], as: UTF8.self)
        let length = head.split(separator: "\r\n").first { $0.lowercased().hasPrefix("content-length:") }.flatMap { Int($0.dropFirst(15).trimmingCharacters(in: .whitespaces)) }
        return data.count - end.upperBound >= length ?? 0
    }
}
