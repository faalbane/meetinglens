import Foundation

struct ModelList: Decodable {
    struct Model: Decodable { let id: String }
    let data: [Model]
}

struct ChatRequest: Encodable {
    struct Message: Encodable {
        let role: String
        let content: String
    }

    /// OpenRouter passes requests on. This keeps them away from companies that store or train on them.
    struct Provider: Encodable { let data_collection = "deny" }

    let model: String
    let messages: [Message]
    let stream = true
    let provider: Provider?

    init(model: String, request: ModelRequest, isOpenRouter: Bool) {
        self.model = model
        messages = [Message(role: "system", content: request.instructions), Message(role: "user", content: request.text)]
        provider = isOpenRouter ? Provider() : nil
    }
}

/// Services report errors as `{"error": {"message": "..."}}`, and some as `{"error": "..."}`.
struct ServiceFailure: Decodable {
    let message: String?
    let code: Int?

    private enum Keys: CodingKey { case error, message, code }

    init(from decoder: any Decoder) throws {
        let outside = try decoder.container(keyedBy: Keys.self)
        if let inside = try? outside.nestedContainer(keyedBy: Keys.self, forKey: .error) {
            message = try? inside.decode(String.self, forKey: .message)
            code = try? inside.decode(Int.self, forKey: .code)
        } else {
            message = try outside.decode(String.self, forKey: .error)
            code = nil
        }
    }
}

/// Puts a reply together, piece by piece as it streams in or from one block of JSON.
struct ChatReader {
    private struct Chunk: Decodable {
        struct Choice: Decodable {
            struct Message: Decodable { let content: String? }
            let delta: Message?
            let message: Message?
            let finish_reason: String?
        }
        let choices: [Choice]?
    }

    private(set) var text = ""
    private var ending: String?
    /// Lines that are not part of a stream: some services answer in one block.
    private var block = ""

    /// True when there is new text.
    mutating func read(_ line: String, host: String) throws -> Bool {
        guard line.hasPrefix("data:") else {
            if !line.hasPrefix(":"), !line.hasPrefix("event:"), !line.hasPrefix("id:") { block += line + "\n" }
            return false
        }
        let data = Data(line.dropFirst(5).utf8)
        return try add(data, host: host)
    }

    /// The whole reply. Throws when it is empty or was cut off.
    mutating func finish(host: String) throws -> String {
        if text.isEmpty, !block.isBlank { _ = try add(Data(block.utf8), host: host) }
        switch ending {
        case "length": throw ModelError.cutOff
        case "content_filter": throw ModelError.refused
        default: break
        }
        guard !text.isBlank else { throw ModelError.unreadable }
        return text
    }

    private mutating func add(_ data: Data, host: String) throws -> Bool {
        if let failure = try? JSONDecoder().decode(ServiceFailure.self, from: data) {
            throw ServiceError.explain(status: failure.code ?? 500, message: failure.message, host: host)
        }
        guard let choice = (try? JSONDecoder().decode(Chunk.self, from: data))?.choices?.first else { return false }
        ending = choice.finish_reason ?? ending
        guard let piece = choice.delta?.content ?? choice.message?.content, !piece.isEmpty else { return false }
        text += piece
        return true
    }
}
