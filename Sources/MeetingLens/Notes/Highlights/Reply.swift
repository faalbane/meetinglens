import Foundation

/// What the other side said right after a sentence.
struct Reply {
    /// Whoever speaks later than this is talking about something else.
    private static let patience: TimeInterval = 6

    /// Nil when nobody answered.
    let index: Int?
    let sentence: Sentence?

    init(to asked: Int, in sentences: [Sentence]) {
        index = sentences.indices[(asked + 1)...].prefix(3).first {
            sentences[$0].speaker != sentences[asked].speaker && sentences[$0].start - sentences[asked].end < Self.patience
        }
        sentence = index.map { sentences[$0] }
    }

    var isRefusal: Bool {
        guard let sentence else { return false }
        return sentence.starts(with: ["no", "not", "wait", "hold on", "sorry i can not", "i can not", "i disagree", "i do not think", "i am not sure",
                                      "i would rather not", "unfortunately", "actually no", "i do not agree", "hmm no", "well no"])
            && !sentence.starts(with: ["no problem", "no worries", "not a problem", "no objections", "no objection"])
    }

    /// Someone spoke, but the question is still open.
    var isEvasive: Bool {
        guard let sentence else { return false }
        return sentence.starts(with: ["maybe", "perhaps", "possibly"]) || sentence.contains(["do not know", "not sure", "no idea", "good question", "have to check", "need to check", "have to ask", "need to ask",
                            "have to find out", "need to find out", "will find out", "will check", "will ask", "let me check", "get back to you",
                            "do not have an answer", "still open", "not decided", "have not decided", "remains to be seen", "hard to say", "too early",
                            "can not say", "will see", "depends", "to be decided", "not clear", "unclear", "do not remember"])
    }
}
