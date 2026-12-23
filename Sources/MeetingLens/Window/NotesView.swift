import SwiftUI

/// Finished notes: action items to check off, and everything else in sections.
struct NotesView: View {
    let model: AppModel
    let meeting: Meeting
    let notes: Notes

    var body: some View {
        VStack(alignment: .leading, spacing: 28) {
            if notes.isEmpty {
                Text("There was nothing to note: no decisions, tasks or open questions were found.").foregroundStyle(Color.softText)
            }
            ForEach(notes.sections.prefix(notes.sectionsBeforeActions), id: \.title, content: section)
            if !notes.actions.isEmpty { actions }
            ForEach(notes.sections.dropFirst(notes.sectionsBeforeActions), id: \.title, content: section)
            credit
        }
    }

    private func section(_ section: Notes.Section) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            SectionTitle(title: section.title, symbol: section.symbol)
            ForEach(section.points.indices, id: \.self) { index in
                HStack(alignment: .firstTextBaseline, spacing: 10) {
                    if section.isList { Circle().fill(Color.you).frame(width: 5, height: 5).offset(y: -3).accessibilityHidden(true) }
                    NoteText(text: section.points[index].text)
                    Spacer(minLength: 0)
                    if let time = section.points[index].time { MomentButton(time: time, show: model.show) }
                }
            }
        }
    }

    private var actions: some View {
        VStack(alignment: .leading, spacing: 10) {
            SectionTitle(title: "Action items", symbol: "checklist")
            ForEach(notes.actions.indices, id: \.self) { index in
                let todo = notes.actions[index]
                HStack(alignment: .firstTextBaseline, spacing: 8) {
                    Toggle(isOn: isDone(index)) {
                        NoteText(text: todo.text).strikethrough(todo.isDone).foregroundStyle(todo.isDone ? Color.softText : .primary)
                    }
                    .toggleStyle(CheckCircle())
                    Spacer(minLength: 0)
                    if let owner = todo.owner { Tag(text: owner, color: owner == Speaker.you.name ? .you : .others) }
                    if let due = todo.due { Tag(text: due, color: .caution) }
                    if let time = todo.time { MomentButton(time: time, show: model.show) }
                }
            }
        }
    }

    private var credit: some View {
        VStack(alignment: .leading, spacing: 10) {
            Divider()
            Text(notes.writer.credit)
            HStack(spacing: 8) {
                Button("Make again") { model.makeNotes(for: meeting.id) }
                MakerMenu(model: model).labelsHidden()
                Text(MakerNote.text(for: .notes, model: model))
            }
            .controlSize(.small)
        }
        .font(.caption)
        .foregroundStyle(Color.softText)
    }

    private func isDone(_ index: Int) -> Binding<Bool> {
        Binding { notes.actions[index].isDone } set: { new in
            model.library.update(meeting.id) { $0.notes?.actions[index].isDone = new }
        }
    }
}

private struct SectionTitle: View {
    let title: String
    let symbol: String

    var body: some View {
        HStack(spacing: 7) {
            Image(systemName: symbol).foregroundStyle(Color.you).accessibilityHidden(true)
            Text(title)
        }
        .font(.system(size: 15, weight: .semibold))
        .accessibilityAddTraits(.isHeader)
    }
}

private struct NoteText: View {
    let text: String

    var body: some View {
        Text(SafeLinks.text(text)).font(.system(size: 14.5)).lineSpacing(4).textSelection(.enabled)
            .fixedSize(horizontal: false, vertical: true)
    }
}

/// Who does it, or by when.
private struct Tag: View {
    let text: String
    let color: Color

    var body: some View {
        Text(text).font(.caption.weight(.medium)).foregroundStyle(color).lineLimit(1)
            .padding(.horizontal, 8).padding(.vertical, 2.5)
            .background(color.opacity(0.12), in: .capsule)
            .fixedSize()
    }
}
