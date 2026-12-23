import Foundation

/// Finds the sentences in which something was settled.
struct DecisionFinder {
    private static let cues = [
        "we agreed", "we all agreed", "we have agreed", "agreed to", "agreed on", "agreed that", "we decided", "we have decided", "decided to", "decided on",
        "decided that", "decided against", "it is decided", "that is decided", "decision is", "settled on", "that is settled", "it is settled",
        "let us go with", "we will go with", "we are going with", "we go with", "going to go with", "let us stick with", "let us stick to", "we will stick with",
        "we are sticking with", "let us move forward with", "we are moving forward with", "we will move forward with", "let us go ahead with",
        "we are going ahead with", "we will go ahead with", "let us do that", "let us do it", "let us postpone", "we will postpone", "we are postponing",
        "let us cancel", "let us drop", "we will drop", "we are dropping", "let us keep", "let us not", "is approved", "signed off on", "that is final",
    ]
    /// About the talk itself, not about its subject.
    private static let smallTalk = [
        "let us keep it short", "let us keep it brief", "let us keep this short", "let us keep this brief", "let us keep going", "let us keep moving",
        "let us not forget", "let us not worry", "let us not get into", "let us not waste",
    ]
    /// In front of a cue they turn it around: "we have not decided", "if we decided to", "did we agree on".
    private static let doubts: Set = ["not", "never", "if", "whether", "until", "before", "once", "should", "could", "would", "maybe", "might", "have we",
                                      "nothing", "nobody", "perhaps", "unless", "haven", "what", "who"]

    private static let proposals = ["should we", "shall we", "could we", "can we", "do we", "would it", "what if", "how about", "what about", "why not", "maybe we"]
    /// How far back the thing that was decided on may be.
    private static let memory: TimeInterval = 60

    let sentences: [Sentence]
    private let topics = Topics()

    init(_ sentences: [Sentence]) {
        self.sentences = sentences
    }

    typealias Finding = (indices: [Int], point: Point)

    /// With the sentences each decision is made of.
    func findings() -> [Finding] {
        sentences.indices.reduce(into: []) { found, index in
            guard let finding = finding(at: index) else { return }
            // "Let's go with that" right after a decision only says it again.
            if !found.contains(where: { $0.indices.contains(finding.indices[0]) }) { found.append(finding) }
        }
    }

    private func finding(at index: Int) -> Finding? {
        let sentence = sentences[index]
        guard !sentence.isQuestion || sentence.asksForConsentOnly, isDecision(sentence), !Reply(to: index, in: sentences).isRefusal else { return nil }
        guard topics.topics(in: sentence.text).isEmpty else { return ([index], Point(text: sentence.plainText, time: sentence.start)) }
        // "Let's go with that" means nothing without what "that" is.
        guard let context = context(of: index) else { return nil }
        let before = sentences[context]
        return ([context, index], Point(text: before.plainText + " " + sentence.plainText, time: before.start))
    }

    /// The proposal that was talked about, or else the sentence before.
    private func context(of index: Int) -> Int? {
        let recent = sentences[..<index].indices.suffix(8).filter { sentences[index].start - sentences[$0].start < Self.memory && !topics.topics(in: sentences[$0].text).isEmpty }
        return recent.last { sentences[$0].contains(Self.proposals) } ?? recent.last { $0 >= index - 2 }
    }

    private func isDecision(_ sentence: Sentence) -> Bool {
        !sentence.contains(Self.smallTalk) && Self.cues.contains { cue in
            guard let start = sentence.index(of: cue) else { return false }
            return !sentence.words[max(start - 4, 0)..<start].contains(where: Self.doubts.contains)
        }
    }
}
