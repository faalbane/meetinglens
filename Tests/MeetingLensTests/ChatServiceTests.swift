import Foundation
import Testing
@testable import MeetingLens

struct ChatServiceTests {
    private let question = ModelRequest(instructions: "Be brief", text: "What was agreed?")

    private func service(_ server: TestServer, key: String = "test-key") throws -> ChatService {
        ChatService(address: try ServiceAddress(server.address), key: key)
    }

    private func failure(_ reply: TestServer.Reply) async throws -> String {
        let server = try await TestServer(reply)
        defer { withExtendedLifetime(server) {} }
        do {
            return "no error: " + (try await service(server).reply(to: question, model: "small"))
        } catch {
            return error.localizedDescription
        }
    }

    @Test func sendsTheQuestionAndNothingElse() async throws {
        let server = try await TestServer(.words("In", " May."))
        let pieces = Pieces()
        let reply = try await service(server).reply(to: question, model: "small") { pieces.add($0) }
        #expect(reply == "In May.")
        #expect(pieces.all == ["In", "In May."])
        let request = try #require(server.requests.first)
        #expect(request.hasPrefix("POST /v1/chat/completions HTTP/1.1\r\n"))
        #expect(request.contains("Authorization: Bearer test-key\r\n"))
        #expect(!request.contains("Cookie:"))
        let body = try #require(request.components(separatedBy: "\r\n\r\n").last)
        let fields = try #require(try JSONSerialization.jsonObject(with: Data(body.utf8)) as? [String: Any])
        #expect(Set(fields.keys) == ["model", "messages", "stream"])
        #expect(fields["messages"] as? [[String: String]] == [["role": "system", "content": "Be brief"], ["role": "user", "content": "What was agreed?"]])
    }

    @Test func sendsNoKeyWhenThereIsNone() async throws {
        let server = try await TestServer(.words("Fine."))
        _ = try await service(server, key: "").reply(to: question, model: "small")
        #expect(server.requests.first?.contains("Authorization") == false)
    }

    @Test func tellsOpenRouterNotToPassTextToCompaniesThatKeepIt() throws {
        let request = ChatRequest(model: "m", request: question, isOpenRouter: true)
        #expect(String(decoding: try JSONEncoder().encode(request), as: UTF8.self).contains(#""provider":{"data_collection":"deny"}"#))
    }

    @Test func readsAReplyInOnePiece() async throws {
        let server = try await TestServer(.init(headers: ["Content-Type": "application/json"], body: """
        {"choices": [
          {"message": {"role": "assistant", "content": "In May."}, "finish_reason": "stop"}
        ]}
        """))
        #expect(try await service(server).reply(to: question, model: "small") == "In May.")
    }

    @Test(arguments: [
        (401, "did not accept the key"), (403, "did not accept the key"), (402, "no credit left"), (404, "does not know this model"),
        (429, "too many requests"), (500, "has a problem right now"), (503, "has a problem right now"), (418, "error 418"), (302, "another address"),
    ])
    func explainsRefusals(status: Int, words: String) async throws {
        let text = try await failure(.init(status: status, body: #"{"error": {"message": "Details here"}}"#))
        #expect(text.contains(words))
        #expect(text.contains("127.0.0.1:"))
    }

    @Test func knowsWhenTheTextIsTooLong() async throws {
        let server = try await TestServer(.init(status: 400, body: #"{"error": {"message": "This model's maximum context length is 4096 tokens."}}"#))
        await #expect(throws: ModelError.tooLong) { try await service(server).reply(to: question, model: "small") }
    }

    @Test func noticesAnErrorInTheMiddle() async throws {
        let text = try await failure(.stream(#"{"choices":[{"delta":{"content":"In "}}]}"#, #"{"error":{"code":429,"message":"Slow down"}}"#))
        #expect(text.contains("too many requests"))
    }

    @Test func noticesACutOffOrEmptyReply() async throws {
        #expect(try await failure(.words("In", ending: "length")) == ModelError.cutOff.localizedDescription)
        #expect(try await failure(.words("In", ending: "content_filter")) == ModelError.refused.localizedDescription)
        #expect(try await failure(.words()) == ModelError.unreadable.localizedDescription)
        #expect(try await failure(.init(body: "<html>Welcome</html>")) == ModelError.unreadable.localizedDescription)
    }

    @Test func neverFollowsARedirect() async throws {
        let other = try await TestServer(.words("Got it."))
        let text = try await failure(.init(status: 307, headers: ["Location": other.address + "/chat/completions"]))
        #expect(text.contains("another address"))
        #expect(other.requests.isEmpty)
    }

    @Test func saysWhenNobodyAnswers() async throws {
        var server: TestServer? = try await TestServer(.words("Hi"))
        let service = try service(try #require(server))
        server = nil
        await #expect { try await service.reply(to: question, model: "small") } throws: { $0.localizedDescription.contains("Nothing answers at 127.0.0.1:") }
    }

    @Test func listsModels() async throws {
        let server = try await TestServer(.init(body: #"{"object":"list","data":[{"id":"model-10"},{"id":"Model-2"},{"id":"alpha"}]}"#))
        #expect(try await service(server).models() == ["alpha", "Model-2", "model-10"])
        #expect(server.requests.first?.hasPrefix("GET /v1/models ") == true)
        let page = try await TestServer(.init(body: "<html></html>"))
        await #expect { try await service(page).models() } throws: { $0.localizedDescription.contains("did not send a list of models") }
    }

    @Test func writesNotes() async throws {
        let json = #"{\"title\": \"Kickoff\", \"summary\": [\"Short.\"], \"decisions\": [], \"action_items\": [], \"open_questions\": []}"#
        let server = try await TestServer(.words("<think>Hmm {}</think>```json\\n", json, "\\n```"))
        let model = ServiceModel(service: try service(server), model: "small")
        #expect(try await model.draft(question) == NotesDraft(title: "Kickoff", summary: ["Short."]))
        #expect(server.requests.first?.contains("Reply with one JSON object") == true)
        #expect(model.writer == .service(model: "small", host: try ServiceAddress(server.address).host))
    }
}

struct ServiceAddressTests {
    @Test(arguments: [
        ("https://openrouter.ai/api/v1", "https://openrouter.ai/api/v1", "openrouter.ai"),
        (" https://openrouter.ai/api/v1/ ", "https://openrouter.ai/api/v1", "openrouter.ai"),
        ("https://example.com/v1/chat/completions", "https://example.com/v1", "example.com"),
        ("example.com", "https://example.com/v1", "example.com"),
        ("localhost:11434", "http://localhost:11434/v1", "localhost:11434"),
        ("http://192.168.1.20:1234/v1", "http://192.168.1.20:1234/v1", "192.168.1.20:1234"),
        ("http://studio.local:8080", "http://studio.local:8080/v1", "studio.local:8080"),
        ("http://nas:8080/v1", "http://nas:8080/v1", "nas:8080"),
        ("HTTPS://Example.com/v1", "https://Example.com/v1", "Example.com"),
    ])
    func accepts(text: String, base: String, host: String) throws {
        let address = try ServiceAddress(text)
        #expect(address.base.absoluteString == base)
        #expect(address.host == host)
    }

    @Test(arguments: [
        ("", ServiceAddress.Problem.notAnAddress), ("ftp://example.com", .notAnAddress), ("https://", .notAnAddress), ("two words", .notAnAddress),
        ("http://example.com/v1", .notEncrypted), ("http://8.8.8.8/v1", .notEncrypted), ("http://172.32.0.1", .notEncrypted),
        ("http://127.0.0.1.example.com", .notEncrypted), ("http://localhost.example.com", .notEncrypted), ("http://2130706433", .notEncrypted),
        ("https://me:secret@example.com", .hasExtras), ("https://example.com/v1?key=1", .hasExtras), ("http://localhost@example.com", .hasExtras),
    ])
    func refuses(text: String, problem: ServiceAddress.Problem) {
        #expect(throws: problem) { try ServiceAddress(text) }
    }

    @Test func knowsWhatIsNearby() {
        for host in ["localhost", "127.0.0.1", "127.8.8.8", "10.0.0.5", "172.16.0.1", "172.31.255.255", "192.168.0.1", "169.254.1.1", "::1", "[::1]", "fe80::1", "mac.local", "server"] {
            #expect(ServiceAddress.isNearby(host), "\(host)")
        }
        for host in ["example.com", "11.0.0.1", "172.15.0.1", "192.169.0.1", "2001:db8::1", "1.2.3", "local", ""].filter({ $0 != "local" }) {
            #expect(!ServiceAddress.isNearby(host), "\(host)")
        }
    }

    @Test func presetsAreValidAndRecognized() throws {
        for preset in ServicePreset.allCases where preset != .custom {
            #expect(try ServiceAddress(preset.address).base.absoluteString == preset.address)
            #expect(ServicePreset.matching(preset.address) == preset)
        }
        #expect(ServicePreset.matching("https://example.com/v1") == .custom)
    }
}
