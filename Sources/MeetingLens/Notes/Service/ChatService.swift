import Foundation

/// The person's own AI service, spoken to in the OpenAI chat format. It gets text and nothing else.
struct ChatService: Sendable {
    let address: ServiceAddress
    let key: String

    /// The models the service offers, by name.
    func models() async throws -> [String] {
        let (bytes, response) = try await send(URLRequest(url: address.base.appending(path: "models")))
        let data = try await body(of: bytes)
        try check(response, data)
        guard let list = try? JSONDecoder().decode(ModelList.self, from: data) else {
            throw ModelError.other("\(address.host) did not send a list of models. Check the address in Settings.")
        }
        return list.data.map(\.id).sorted { $0.localizedStandardCompare($1) == .orderedAscending }
    }

    /// Calls `onText` with the reply so far while it is being written.
    func reply(to request: ModelRequest, model: String, onText: @Sendable (String) -> Void = { _ in }) async throws -> String {
        var web = URLRequest(url: address.base.appending(path: "chat/completions"))
        web.httpMethod = "POST"
        web.setValue("application/json", forHTTPHeaderField: "Content-Type")
        web.httpBody = try JSONEncoder().encode(ChatRequest(model: model, request: request, isOpenRouter: address.host == "openrouter.ai"))
        let (bytes, response) = try await send(web)
        guard (200..<300).contains(response.statusCode) else {
            try check(response, await body(of: bytes))
            throw ModelError.unreadable
        }
        var reader = ChatReader()
        do {
            for try await line in bytes.lines where try reader.read(line, host: address.host) { onText(reader.text) }
        } catch let error as URLError {
            throw ServiceError.explain(error, address: address)
        }
        return try reader.finish(host: address.host)
    }

    private func send(_ request: URLRequest) async throws -> (URLSession.AsyncBytes, HTTPURLResponse) {
        var request = request
        if !key.isEmpty { request.setValue("Bearer \(key)", forHTTPHeaderField: "Authorization") }
        do {
            let (bytes, response) = try await ServiceSession.shared.bytes(for: request)
            guard let response = response as? HTTPURLResponse else { throw ModelError.unreadable }
            return (bytes, response)
        } catch let error as URLError {
            throw ServiceError.explain(error, address: address)
        }
    }

    private func body(of bytes: URLSession.AsyncBytes) async throws -> Data {
        do {
            // A list of models is a few hundred kilobytes. Anything endless is not for us.
            return try await bytes.prefix(8_000_000).reduce(into: Data()) { $0.append($1) }
        } catch let error as URLError {
            throw ServiceError.explain(error, address: address)
        }
    }

    private func check(_ response: HTTPURLResponse, _ data: Data) throws {
        guard !(200..<300).contains(response.statusCode) else { return }
        let message = (try? JSONDecoder().decode(ServiceFailure.self, from: data))?.message
        throw ServiceError.explain(status: response.statusCode, message: message, host: address.host)
    }
}

/// A model at the person's own service, for notes and answers.
struct ServiceModel: TextModel {
    let service: ChatService
    let model: String

    var writer: Notes.Writer { .service(model: model, host: service.address.host) }
    /// Servers on this Mac usually start models with room for 4,096 tokens, and some cut off the rest without a word.
    var capacity: Int { service.address.isNearby ? 2_300 : 60_000 }

    func draft(_ request: ModelRequest) async throws -> NotesDraft {
        let instructions = request.instructions + "\n\n" + Prompts.jsonFormat
        return try DraftReader.draft(from: await service.reply(to: ModelRequest(instructions: instructions, text: request.text), model: model))
    }

    func reply(_ request: ModelRequest, onText: @escaping @Sendable (String) -> Void) async throws -> String {
        DraftReader.withoutThoughts(try await service.reply(to: request, model: model) { onText(DraftReader.withoutThoughts($0)) })
    }
}
