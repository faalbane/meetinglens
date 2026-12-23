import Foundation

/// Finds the sentences in which someone takes on a task or is given one. Only clear cases count:
/// "I will send the contract", not "I will be honest".
struct TaskFinder {
    struct Finding: Equatable {
        /// The sentence it is in.
        let index: Int
        var task: Todo
        /// The answer that says by when, if there is one.
        var answer: Int?
    }

    private enum Subject { case speaker, listener, nobody }

    private struct Cue {
        let phrase: String
        let subject: Subject
        /// Sounds like a task only when there is a date as well.
        var needsDate = false
        /// "I will have it on Monday" is a task, "we will have a break on Monday" is not.
        var takesVagueVerbs = true
        /// "You need to send it" is a request, "What do you need to send it?" is not.
        var fitsQuestions = true
    }

    private let sentences: [Sentence]
    private let dates = DueDate()

    init(_ sentences: [Sentence]) {
        self.sentences = sentences
    }

    func findings() -> [Finding] {
        sentences.indices.reduce(into: []) { found, index in
            guard var finding = finding(at: index) else { return }
            if let old = found.firstIndex(where: { isSame($0, finding) }) {
                // Said again at the end of the meeting, often with more detail.
                finding.task.due = finding.task.due ?? found[old].task.due
                if found[old].task.due == nil { found[old].task.due = finding.task.due }
            } else {
                found.append(finding)
            }
        }
    }

    private func finding(at index: Int) -> Finding? {
        let sentence = sentences[index]
        let due = dates.phrase(in: sentence.text)
        if let cue = Self.promises.first(where: { matches($0, sentence, hasDate: due != nil) }), !sentence.isQuestion || sentence.asksForConsentOnly {
            return finding(index, owner: owner(cue.subject, sentence), due: due)
        }
        if let name = nameThatWill(sentence, hasDate: due != nil) {
            return finding(index, owner: name, due: due)
        }
        if let cue = Self.requests.first(where: { matches($0, sentence, hasDate: due != nil) }) {
            let reply = Reply(to: index, in: sentences)
            guard !reply.isRefusal else { return nil }
            var finding = finding(index, owner: nameAsked(sentence) ?? owner(cue.subject, sentence), due: due)
            if due == nil, let answer = reply.sentence, let date = dates.phrase(in: answer.text) {
                finding.task.due = date
                finding.answer = reply.index
            }
            return finding
        }
        return nil
    }

    private func finding(_ index: Int, owner: String?, due: String?) -> Finding {
        Finding(index: index, task: Todo(text: sentences[index].plainText, owner: owner, due: due, time: sentences[index].start))
    }

    private func owner(_ subject: Subject, _ sentence: Sentence) -> String? {
        switch subject {
        case .speaker: sentence.speaker.name
        case .listener: (sentence.speaker == .you ? Speaker.others : .you).name
        case .nobody: nil
        }
    }

    // MARK: Rules

    private static let promises = [
        Cue(phrase: "i will", subject: .speaker), Cue(phrase: "i am going to", subject: .speaker),
        Cue(phrase: "i need to", subject: .speaker), Cue(phrase: "i have to", subject: .speaker), Cue(phrase: "i must", subject: .speaker),
        Cue(phrase: "i can", subject: .speaker, takesVagueVerbs: false),
        Cue(phrase: "let me", subject: .speaker, needsDate: true), Cue(phrase: "i should", subject: .speaker, needsDate: true),
        Cue(phrase: "let us", subject: .nobody, needsDate: true), Cue(phrase: "we should", subject: .nobody, needsDate: true),
        Cue(phrase: "we will", subject: .nobody, takesVagueVerbs: false), Cue(phrase: "we are going to", subject: .nobody, takesVagueVerbs: false),
        Cue(phrase: "we need to", subject: .nobody, takesVagueVerbs: false), Cue(phrase: "we have to", subject: .nobody, takesVagueVerbs: false),
        Cue(phrase: "we must", subject: .nobody, takesVagueVerbs: false), Cue(phrase: "they will", subject: .nobody, takesVagueVerbs: false),
        Cue(phrase: "he will", subject: .nobody, takesVagueVerbs: false), Cue(phrase: "she will", subject: .nobody, takesVagueVerbs: false),
    ]
    private static let requests = [
        Cue(phrase: "can you", subject: .listener), Cue(phrase: "could you", subject: .listener), Cue(phrase: "would you", subject: .listener),
        Cue(phrase: "will you", subject: .listener), Cue(phrase: "i need you to", subject: .listener), Cue(phrase: "please", subject: .listener),
        Cue(phrase: "you need to", subject: .listener, takesVagueVerbs: false, fitsQuestions: false),
        Cue(phrase: "you will", subject: .listener, takesVagueVerbs: false, fitsQuestions: false),
    ]

    /// "If I can send it", "what we need to fix": not a promise.
    private static let doubts: Set = ["if", "whether", "that", "what", "who", "when", "unless", "until", "where", "how", "why", "which", "because"]
    private static let fillers: Set = ["also", "just", "then", "definitely", "probably", "quickly", "please", "personally", "really", "all", "both", "now",
                                       "go", "ahead", "and", "try", "to", "still", "certainly", "gladly", "happily", "maybe", "actually", "simply"]
    private static let refusals: Set = ["not", "never", "no", "hardly"]

    private func matches(_ cue: Cue, _ sentence: Sentence, hasDate: Bool) -> Bool {
        guard let start = sentence.index(of: cue.phrase), start == 0 || !Self.doubts.contains(sentence.words[start - 1]) else { return false }
        guard !cue.needsDate || hasDate, cue.fitsQuestions || !sentence.isQuestion else { return false }
        let rest = sentence.words.dropFirst(start + cue.phrase.split(separator: " ").count)
        return hasTask(rest, vagueVerbs: cue.takesVagueVerbs && hasDate)
    }

    /// Whether the words after "I will" say something that can be ticked off.
    private func hasTask(_ words: ArraySlice<String>, vagueVerbs: Bool) -> Bool {
        let rest = words.drop { Self.fillers.contains($0) }
        guard let verb = rest.first, !Self.refusals.contains(verb) else { return false }
        let text = rest.prefix(5).joined(separator: " ") + " "
        guard !TaskWords.smallTalk.contains(where: { text.hasPrefix($0 + " ") }) else { return false }
        if TaskWords.verbs.contains(verb) || TaskWords.phrases.contains(where: { text.hasPrefix($0 + " ") }) { return true }
        // "I will do Friday" is about a free day, not about a task.
        return vagueVerbs && TaskWords.vagueVerbs.contains(verb) && !TaskWords.days.contains(rest.dropFirst().first ?? "")
    }

    /// "Priya will send the slides": the name, when the sentence starts with one.
    private func nameThatWill(_ sentence: Sentence, hasDate: Bool) -> String? {
        guard !sentence.isQuestion, let name = leadingName(sentence.plainText) else { return nil }
        let words = Sentence.words(in: sentence.plainText)
        for cue in ["will", "is going to", "needs to", "has to"] {
            let cue = cue.split(separator: " ").map(String.init)
            if words.dropFirst().starts(with: cue), hasTask(words.dropFirst(1 + cue.count), vagueVerbs: hasDate) { return name }
        }
        return nil
    }

    /// "Priya, can you ..." or "Can you ..., Priya?"
    private func nameAsked(_ sentence: Sentence) -> String? {
        let parts = sentence.plainText.split(separator: ",").map { $0.trimmingCharacters(in: CharacterSet(charactersIn: " .?!")) }
        guard parts.count > 1 else { return nil }
        return [parts[0], parts[parts.count - 1]].first { !$0.contains(" ") && leadingName($0) != nil }
    }

    private func leadingName(_ text: String) -> String? {
        let word = text.prefix { $0.isLetter }
        guard word.count > 1, word.first?.isUppercase == true, !TaskWords.notNames.contains(word.lowercased()) else { return nil }
        return String(word)
    }

    private func isSame(_ a: Finding, _ b: Finding) -> Bool {
        let first = Set(sentences[a.index].words.filter { $0.count > 3 }), second = Set(sentences[b.index].words.filter { $0.count > 3 })
        guard !first.isEmpty, !second.isEmpty else { return false }
        return Double(first.intersection(second).count) >= 0.6 * Double(min(first.count, second.count))
    }
}
