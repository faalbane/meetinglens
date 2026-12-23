import Foundation

/// Finds questions that were left without an answer.
struct QuestionFinder {
    private static let openPoints = [
        "open question", "still need to decide", "still have to decide", "still need to figure out", "still have to figure out", "still need to find out",
        "still have to find out", "not decided yet", "not decided if", "not decided whether", "not decided who", "not decided what", "not decided when",
        "not decided where", "not decided how", "not decided which", "still unclear", "not clear yet", "still waiting for", "still waiting to hear",
        "do not know yet", "still do not know",
    ]
    /// About the call itself, or only polite.
    private static let smallTalk = [
        "hear me", "see my screen", "see the screen", "how are you", "how is it going", "how was your", "shall we start", "should we start", "can we start",
        "make sense", "any questions", "what do you think", "you know", "are you there", "is that okay", "sounds good", "share my screen", "anything else",
        "ready", "how do you do", "still there",
    ]

    private let sentences: [Sentence]
    private let topics = Topics()

    init(_ sentences: [Sentence]) {
        self.sentences = sentences
    }

    func findings() -> [(index: Int, point: Point)] {
        sentences.indices.compactMap { index in
            let sentence = sentences[index]
            guard sentence.words.count > 3, !sentence.contains(Self.smallTalk) else { return nil }
            let isOpen = sentence.isQuestion ? isUnanswered(index) : sentence.contains(Self.openPoints) && !topics.topics(in: sentence.text).isEmpty
            return isOpen ? (index, Point(text: sentence.plainText, time: sentence.start)) : nil
        }
    }

    private func isUnanswered(_ index: Int) -> Bool {
        let reply = Reply(to: index, in: sentences)
        guard reply.sentence == nil else { return reply.isEvasive }
        // The next speaker may be another person on the same side, so only silence counts.
        return index + 1 == sentences.count || sentences[index + 1].start - sentences[index].end > 6
    }
}
