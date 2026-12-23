import FoundationModels
import Foundation

/// Apple Intelligence. The two closures are all that touches the framework, so everything around
/// them can be tested on a Mac without it.
struct AppleModel: TextModel {
    let writer = Notes.Writer.appleIntelligence
    /// The model reads 4,096 tokens in all: our instructions, the transcript and its own reply.
    let capacity = 2_300

    var makeDraft: @Sendable (ModelRequest) async throws -> AppleDraft = { request in
        try await session(for: request).respond(to: request.text, generating: AppleDraft.self, options: options).content
    }
    var makeReply: @Sendable (ModelRequest, (String) -> Void) async throws -> String = { request, onText in
        var text = ""
        for try await snapshot in session(for: request).streamResponse(to: request.text, options: options) {
            text = snapshot.content
            onText(text)
        }
        return text
    }

    func draft(_ request: ModelRequest) async throws -> NotesDraft {
        try await explained { try await makeDraft(request).notes }
    }

    func reply(_ request: ModelRequest, onText: @escaping @Sendable (String) -> Void) async throws -> String {
        try await explained { try await makeReply(request, onText) }
    }

    /// A new session every time: an old one would fill up with the parts it has already read.
    private static func session(for request: ModelRequest) -> LanguageModelSession {
        // Meetings are full of things a chat should not say. Here they are only written down.
        let model = SystemLanguageModel(guardrails: .permissiveContentTransformations)
        return LanguageModelSession(model: model, instructions: request.instructions)
    }

    private static let options = GenerationOptions(sampling: .greedy)

    private func explained<Result>(_ work: () async throws -> Result) async throws -> Result {
        do {
            return try await work()
        } catch let error as LanguageModelSession.GenerationError {
            throw Self.explain(error)
        }
    }

    static func explain(_ error: LanguageModelSession.GenerationError) -> ModelError {
        switch error {
        case .exceededContextWindowSize: .tooLong
        case .guardrailViolation, .refusal: .refused
        case .decodingFailure: .unreadable
        case .assetsUnavailable: .other(AppleAvailability.modelNotReady.explanation)
        case .unsupportedLanguageOrLocale: .other("Apple Intelligence does not know the language of this meeting. Highlights always work.")
        case .rateLimited, .concurrentRequests: .other("Apple Intelligence is busy. Try again in a moment.")
        default: .other(error.localizedDescription)
        }
    }
}

/// What the model fills in. The descriptions are part of what it is told.
@Generable
struct AppleDraft {
    @Guide(description: "What the meeting was about, in at most six words")
    var title: String
    @Guide(description: "One to three short paragraphs", .maximumCount(3))
    var summary: [String]
    @Guide(description: "What they agreed on. Empty when they agreed on nothing", .maximumCount(8))
    var decisions: [String]
    @Guide(description: "What someone said they will do or was asked to do. Empty when there is nothing", .maximumCount(10))
    var actions: [Action]
    @Guide(description: "Questions that nobody answered. Empty when there are none", .maximumCount(6))
    var questions: [String]

    @Generable
    struct Action {
        @Guide(description: "What has to be done")
        var task: String
        @Guide(description: "Who does it, only if that was said")
        var owner: String?
        @Guide(description: "By when, only if that was said")
        var due: String?
    }

    var notes: NotesDraft {
        NotesDraft(title: title, summary: summary.tidy, decisions: decisions.tidy,
                   actions: actions.compactMap { Todo(task: $0.task, owner: $0.owner, due: $0.due) }, questions: questions.tidy)
    }
}

/// Whether Apple Intelligence can be used, and if not, what to do about it.
enum AppleAvailability: Equatable {
    case ready, notEligible, turnedOff, modelNotReady, otherLanguage

    static func current(for language: String) -> AppleAvailability {
        let model = SystemLanguageModel.default
        switch model.availability {
        case .available: return model.supportsLocale(Locale(identifier: language)) ? .ready : .otherLanguage
        case .unavailable(.deviceNotEligible): return .notEligible
        case .unavailable(.appleIntelligenceNotEnabled): return .turnedOff
        case .unavailable: return .modelNotReady
        }
    }

    var explanation: String {
        switch self {
        case .ready: "Apple Intelligence is ready."
        case .notEligible: "This Mac cannot run Apple Intelligence. Use Highlights or your own AI service."
        case .turnedOff: "Apple Intelligence is turned off on this Mac. Turn it on in System Settings."
        case .modelNotReady: "Apple Intelligence is still being downloaded by macOS. Try again later."
        case .otherLanguage: "Apple Intelligence does not know the language of this meeting yet. Highlights always work."
        }
    }

    /// The page of System Settings that helps, if one does.
    var settings: URL? {
        self == .turnedOff || self == .modelNotReady ? URL(string: "x-apple.systempreferences:com.apple.Siri-Settings.extension") : nil
    }
}
