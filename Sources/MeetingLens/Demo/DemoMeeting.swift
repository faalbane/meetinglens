import Foundation

/// An invented meeting, written down in a way that is easy to read here.
struct DemoMeeting: Sendable {
    let title: String
    let daysAgo: Int
    let hour: Int
    var minute = 0
    var ownNotes = ""
    /// One line for each turn: who, when, and the words.
    let transcript: String
    /// What a model writes about it.
    var draft = NotesDraft()
    var notes = NotesKind.none
    var answers: [Answer] = []
    /// Prepared answers, by question.
    var replies: [String: String] = [:]

    enum NotesKind { case none, highlights, model }

    var segments: [Segment] { Self.segments(in: transcript) }

    /// Lines such as `others 0:27 That works.`
    static func segments(in transcript: String) -> [Segment] {
        transcript.split(separator: "\n").compactMap { line in
            let parts = line.split(separator: " ", maxSplits: 2)
            guard parts.count == 3, let speaker = Speaker(rawValue: String(parts[0])), let start = TimeInterval(timecode: parts[1]) else { return nil }
            let text = String(parts[2])
            return Segment(speaker: speaker, start: start, end: start + Self.length(of: text), text: text)
        }
    }

    /// How long it takes to say.
    static func length(of text: String) -> TimeInterval {
        (Double(text.split(separator: " ").count) * 0.36 * 100).rounded() / 100
    }

    func meeting(now: Date, calendar: Calendar = .current) -> Meeting {
        let day = calendar.date(byAdding: .day, value: -daysAgo, to: now) ?? now
        let planned = calendar.date(bySettingHour: hour, minute: minute, second: 0, of: day) ?? day
        // Nobody has had a meeting that is still to come.
        let started = min(planned, now.addingTimeInterval(-3600))
        var meeting = Meeting(title: title, started: started, language: "en_US")
        meeting.status = .finished
        meeting.ownNotes = ownNotes
        meeting.segments = segments
        meeting.length = (meeting.segments.last?.end ?? 0) + 9
        meeting.answers = answers
        switch notes {
        case .none: break
        case .highlights: meeting.notes = Highlights.notes(for: meeting, now: started)
        case .model: meeting.notes = draft.notes(about: TranscriptText(meeting.segments), written: started.addingTimeInterval(meeting.length + 60))
        }
        return meeting
    }
}

private extension NotesDraft {
    func notes(about transcript: TranscriptText, written: Date) -> Notes {
        let relevance = Relevance(transcript)
        func points(_ texts: [String]) -> [Point] { texts.map { Point(text: $0, time: relevance.moment(of: $0)) } }
        var tasks = actions
        for index in tasks.indices where tasks[index].time == nil { tasks[index].time = relevance.moment(of: tasks[index].text) }
        return Notes(title: title, summary: summary.map { Point(text: $0) }, decisions: points(decisions), actions: tasks,
                     questions: points(questions), writer: .appleIntelligence, written: written)
    }
}
