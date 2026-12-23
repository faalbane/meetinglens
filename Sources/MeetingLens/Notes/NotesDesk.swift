import Foundation

/// Makes notes and answers questions, one thing at a time for each meeting. This is where the free
/// version ends, so nothing can get around it.
@MainActor @Observable
final class NotesDesk {
    enum Work: Equatable {
        /// Parts read so far, and parts in all.
        case notes(done: Int, all: Int)
        case answer(to: String, soFar: String)
    }

    struct Problem: Equatable {
        let text: String
        /// The question that got no answer, so that nobody has to type it again.
        var question: String?
    }

    private(set) var work: [Meeting.ID: Work] = [:]
    private(set) var problems: [Meeting.ID: Problem] = [:]

    /// Called when someone wants more than the free version has.
    @ObservationIgnored var onOffer: () -> Void = {}
    /// Called with every meeting that a model has worked on.
    @ObservationIgnored var onAIUsed: (Meeting.ID) -> Void = { _ in }

    private let library: Library
    private let access: @MainActor () -> Access
    /// The model the person has chosen, for a language. Throws when it cannot be used, and says why.
    private let model: @MainActor (String) throws -> any TextModel
    @ObservationIgnored private var tasks: [Meeting.ID: Task<Void, Never>] = [:]

    init(library: Library, access: @escaping @MainActor () -> Access, model: @escaping @MainActor (String) throws -> any TextModel) {
        self.library = library
        self.access = access
        self.model = model
    }

    /// Notes by rules. Always possible.
    func makeHighlights(for id: Meeting.ID) {
        run(id, as: .notes(done: 0, all: 1)) { [weak self] meeting in
            let notes = await Task.detached { Highlights.notes(for: meeting, now: .now) }.value
            self?.keep(notes, in: id)
        }
    }

    /// Notes by the chosen model.
    func makeNotes(for id: Meeting.ID) {
        guard access().allowsAI(for: id) else { return onOffer() }
        run(id, as: .notes(done: 0, all: 1)) { [weak self] meeting in
            guard let self else { return }
            let model = try model(meeting.language)
            let notes = try await ModelNotes(model: model).notes(for: meeting, now: .now) { done, all in
                Task { @MainActor in self.show(.notes(done: done, all: all), for: id) }
            }
            keep(notes, in: id)
            onAIUsed(id)
        }
    }

    func ask(_ question: String, about id: Meeting.ID) {
        let question = question.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !question.isEmpty else { return }
        guard access().allowsAI(for: id) else { return onOffer() }
        run(id, as: .answer(to: question, soFar: "")) { [weak self] meeting in
            guard let self else { return }
            let answer = try await Question(model: model(meeting.language)).answer(question, about: meeting) { text in
                Task { @MainActor in self.show(.answer(to: question, soFar: text), for: id) }
            }
            library.update(id) { $0.answers.append(answer) }
            onAIUsed(id)
        }
    }

    func cancel(_ id: Meeting.ID) {
        tasks[id]?.cancel()
        tasks[id] = nil
        work[id] = nil
    }

    func dismissProblem(_ id: Meeting.ID) {
        problems[id] = nil
    }

    private func run(_ id: Meeting.ID, as first: Work, _ body: @escaping @MainActor (Meeting) async throws -> Void) {
        guard work[id] == nil, let meeting = library[id] else { return }
        work[id] = first
        problems[id] = nil
        tasks[id] = Task {
            do {
                try await body(meeting)
            } catch {
                guard !Task.isCancelled else { return }
                if !(error is CancellationError) { problems[id] = Problem(text: error.localizedDescription, question: Self.question(in: first)) }
            }
            guard !Task.isCancelled else { return }
            work[id] = nil
            tasks[id] = nil
        }
    }

    /// Reports can arrive late. They must not bring back work that is done.
    private func show(_ progress: Work, for id: Meeting.ID) {
        if work[id] != nil { work[id] = progress }
    }

    private func keep(_ notes: Notes, in id: Meeting.ID) {
        guard !Task.isCancelled else { return }
        library.update(id) { meeting in
            var notes = notes
            let done = meeting.notes?.actions.filter(\.isDone) ?? []
            for index in notes.actions.indices where done.contains(where: { Likeness.isSame($0.text, notes.actions[index].text) }) {
                notes.actions[index].isDone = true
            }
            if meeting.title.isBlank, let title = notes.title { meeting.title = title }
            meeting.notes = notes
        }
    }

    private static func question(in work: Work) -> String? {
        if case .answer(let question, _) = work { question } else { nil }
    }
}
