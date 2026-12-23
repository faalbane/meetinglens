import SwiftUI

/// The person's own notes first, then what the app made of the transcript.
struct NotesPage: View {
    let model: AppModel
    let meeting: Meeting

    var body: some View {
        ScrollView {
            Column {
                MeetingHeader(model: model, meeting: meeting)
                GrowingEditor(text: ownNotes, prompt: "Add your own notes").padding(.bottom, 28)
                if let problem = model.desk.problems[meeting.id], problem.question == nil {
                    ProblemNotice(model: model, meeting: meeting, problem: problem).padding(.bottom, 20)
                }
                if case .notes(let done, let all) = model.desk.work[meeting.id] {
                    NotesProgress(done: done, all: all) { model.desk.cancel(meeting.id) }
                } else if let notes = meeting.notes {
                    NotesView(model: model, meeting: meeting, notes: notes)
                } else if meeting.hasWords {
                    MakeNotesCard(model: model, meeting: meeting)
                } else {
                    Text("Nobody spoke while this was recorded, so there is no transcript.").foregroundStyle(Color.softText)
                }
            }
        }
    }

    private var ownNotes: Binding<String> {
        Binding { meeting.ownNotes } set: { new in model.library.update(meeting.id) { $0.ownNotes = new } }
    }
}

/// An editor that is exactly as high as its text, so that the page around it scrolls.
private struct GrowingEditor: View {
    @Binding var text: String
    let prompt: String

    var body: some View {
        // The editor cannot say how high its text is. This text can, and it breaks its lines the same way.
        Text(text.isEmpty || text.hasSuffix("\n") ? text + " " : text)
            .font(.system(size: 14.5))
            .lineSpacing(4)
            .padding(.trailing, 5)
            .frame(maxWidth: .infinity, alignment: .leading)
            .hidden()
            .overlay { NotesEditor(text: $text, prompt: prompt).scrollDisabled(true) }
    }
}

private struct NotesProgress: View {
    let done: Int
    let all: Int
    let cancel: () -> Void

    var body: some View {
        HStack(spacing: 12) {
            if all > 1 {
                ProgressView(value: Double(done), total: Double(all)).frame(width: 120)
                Text("Reading part \(min(done + 1, all)) of \(all)")
            } else {
                ProgressView().controlSize(.small)
                Text("Writing the notes")
            }
            Spacer()
            Button("Cancel", action: cancel)
        }
        .padding(16)
        .background(Color.card, in: .rect(cornerRadius: 14))
    }
}

/// Why something did not work, with a way out.
struct ProblemNotice: View {
    let model: AppModel
    let meeting: Meeting
    let problem: NotesDesk.Problem

    var body: some View {
        Notice(text: problem.text) {
            Button("Try again") {
                if let question = problem.question { model.desk.ask(question, about: meeting.id) } else { model.makeNotes(for: meeting.id) }
            }
            Button("Settings") { model.showSettings() }
            if model.settings.maker == .apple, let page = model.apple(meeting.language).settings {
                Button("Open System Settings") { NSWorkspace.shared.open(page) }
            }
            Button("Close") { model.desk.dismissProblem(meeting.id) }
        }
    }
}
