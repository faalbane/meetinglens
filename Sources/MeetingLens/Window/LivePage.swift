import SwiftUI

/// A meeting before and while it is recorded: a place to type, the transcript beside it as it grows,
/// and the controls below.
struct LivePage: View {
    let model: AppModel

    var body: some View {
        HStack(spacing: 0) {
            VStack(alignment: .leading, spacing: 0) {
                LiveNotices(model: model).padding(.bottom, 16)
                Notepad(title: title, notes: notes, started: model.library[model.session.meeting]?.started ?? .now)
            }
            .frame(maxWidth: 640)
            .padding(.top, 20)
            .padding(.horizontal, 36)
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
            if model.session.meeting != nil {
                LiveTranscriptView(model: model, language: language)
                    .frame(minWidth: 270, idealWidth: 350, maxWidth: 400)
                    .padding([.vertical, .trailing], 12)
            }
        }
        .safeAreaBar(edge: .bottom) {
            VStack(spacing: 28) {
                if model.library.isLoaded, model.library.meetings.isEmpty { FirstMeeting() }
                ControlBar(model: model)
            }
            .padding(.bottom, 18)
        }
        .navigationTitle("")
    }

    private var language: String {
        model.languages.first { $0.id == model.settings.language }?.name ?? "this language"
    }

    private var title: Binding<String> {
        Binding { model.library[model.session.meeting]?.title ?? model.draft.title } set: { new in
            if let id = model.session.meeting { model.library.update(id) { $0.title = new } } else { model.draft.title = new }
        }
    }

    private var notes: Binding<String> {
        Binding { model.library[model.session.meeting]?.ownNotes ?? model.draft.notes } set: { new in
            if let id = model.session.meeting { model.library.update(id) { $0.ownNotes = new } } else { model.draft.notes = new }
        }
    }
}

private struct Notepad: View {
    @Binding var title: String
    @Binding var notes: String
    let started: Date
    @FocusState private var focus: Field?

    private enum Field { case title, notes }

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            TitleField(title: $title, prompt: "New meeting")
                .focused($focus, equals: .title)
                .onSubmit { focus = .notes }
            Text(started.formatted(date: .complete, time: .omitted)).font(.callout).foregroundStyle(Color.softText)
            NotesEditor(text: $notes, prompt: "Type what matters to you. It comes first in the finished notes and is never changed.")
                .focused($focus, equals: .notes)
                .padding(.top, 14)
        }
        .onAppear { focus = .notes }
    }
}

/// The title of a meeting, written like a heading.
struct TitleField: View {
    @Binding var title: String
    let prompt: String

    var body: some View {
        TextField("Title", text: $title, prompt: Text(prompt), axis: .vertical)
            .textFieldStyle(.plain)
            .font(.system(size: 28, weight: .semibold, design: .serif))
            .lineLimit(1...3)
            .accessibilityLabel("Title")
    }
}

/// Plain text without the frame of a text field.
struct NotesEditor: View {
    @Binding var text: String
    let prompt: String

    var body: some View {
        TextEditor(text: $text)
            .font(.system(size: 14.5))
            .lineSpacing(4)
            .scrollContentBackground(.hidden)
            // A text view indents its text by five points. This lines it up with everything else.
            .padding(.leading, -5)
            .overlay(alignment: .topLeading) {
                if text.isEmpty {
                    Text(prompt).font(.system(size: 14.5)).foregroundStyle(Color.softText).allowsHitTesting(false)
                }
            }
            .accessibilityLabel("My notes")
    }
}
