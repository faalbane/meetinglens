import Foundation

/// Notes without any model: rules that pick out what was promised, agreed and asked. Everything in
/// them is a quote. Promises, decisions and questions are found in English only.
enum Highlights {
    static func notes(for meeting: Meeting, now: Date) -> Notes {
        let sentences = Sentence.sentences(in: meeting.segments)
        var notes = Notes(writer: .highlights, written: now)
        var used: Set<Int> = []

        if isEnglish(meeting.language) {
            let decisions = DecisionFinder(sentences).findings()
            used.formUnion(decisions.flatMap(\.indices))
            notes.decisions = decisions.map(\.point)

            let tasks = TaskFinder(sentences).findings().filter { !used.contains($0.index) }
            used.formUnion(tasks.map(\.index) + tasks.compactMap(\.answer))
            notes.actions = tasks.map(\.task)

            let questions = QuestionFinder(sentences).findings().filter { !used.contains($0.index) }
            used.formUnion(questions.map(\.index))
            notes.questions = questions.map(\.point)
        }

        let key = KeySentences(sentences, hints: meeting.ownNotes).indices(besides: used)
        used.formUnion(key)
        notes.summary = key.map { Point(text: sentences[$0].plainText, time: sentences[$0].start) }

        let finder = FigureFinder()
        notes.figures = sentences.indices.filter { !used.contains($0) && finder.hasFigure(sentences[$0]) }.prefix(10)
            .map { Point(text: sentences[$0].plainText, time: sentences[$0].start) }
        return notes
    }

    static func isEnglish(_ language: String) -> Bool {
        Locale(identifier: language).language.languageCode == .english
    }
}
