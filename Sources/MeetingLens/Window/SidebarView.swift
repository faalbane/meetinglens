import SwiftUI

/// All meetings by day, and the search.
struct SidebarView: View {
    @Bindable var model: AppModel
    let isFocused: FocusState<Bool>.Binding
    /// Nil while nobody searches.
    @State private var hits: [Search.Hit]?

    var body: some View {
        List(selection: $model.selection) {
            if hits == nil, let live = model.library[model.session.meeting] {
                RecordingRow(title: live.title, model: model).tag(live.id)
            }
            ForEach(Day.days(of: shown, now: .now)) { day in
                Section {
                    ForEach(day.meetings) { meeting in
                        MeetingRow(meeting: meeting, line: line(for: meeting), search: hits == nil ? nil : Search(model.search))
                            .tag(meeting.id)
                            .contextMenu { MeetingMenu(model: model, meeting: meeting) }
                    }
                } header: {
                    Text(day.title).foregroundStyle(Color.softText)
                }
            }
            if hits == nil, !model.library.unreadable.isEmpty {
                Section {
                    ForEach(model.library.unreadable, id: \.self) { UnreadableRow(file: $0) }
                } header: {
                    Text("Could not be read").foregroundStyle(Color.softText)
                }
            }
        }
        .focused(isFocused)
        .searchable(text: $model.search, isPresented: $model.isSearching, placement: .sidebar, prompt: "Search meetings")
        .task(id: SearchKey(text: model.search, meetings: model.library.meetings.count)) { await search() }
        .overlay { if model.library.isLoaded, shown.isEmpty, model.session.meeting == nil { nothing } }
        .safeAreaInset(edge: .bottom) { problems }
        .onDeleteCommand { model.deleting = model.library[model.selection] }
        .toolbar {
            ToolbarItem {
                Button("New meeting", systemImage: "square.and.pencil") { model.newMeeting() }
                    .help("New meeting")
                    .disabled(model.recorder.isBusy)
            }
        }
    }

    private struct SearchKey: Equatable {
        let text: String
        let meetings: Int
    }

    private var shown: [Meeting] {
        guard let hits else { return model.library.meetings.filter { $0.id != model.session.meeting } }
        let found = Set(hits.map(\.meeting))
        return model.library.meetings.filter { found.contains($0.id) }
    }

    private func line(for meeting: Meeting) -> String? {
        hits?.first { $0.meeting == meeting.id }?.line
    }

    private func search() async {
        guard let search = Search(model.search) else { return hits = nil }
        try? await Task.sleep(for: .milliseconds(120))
        let meetings = model.library.meetings
        let found = await Task.detached(priority: .userInitiated) { search.hits(in: meetings) }.value
        if !Task.isCancelled { hits = found }
    }

    @ViewBuilder private var nothing: some View {
        if hits != nil {
            EmptyList(symbol: "magnifyingglass", title: "Nothing found", text: "No meeting has all of these words in its title, notes or transcript.")
        } else {
            EmptyList(symbol: "waveform", title: "No meetings yet", text: "Your meetings will be listed here, day by day.")
        }
    }

    @ViewBuilder private var problems: some View {
        VStack(spacing: 8) {
            if let problem = model.library.saveProblem {
                Notice(text: "Your last changes are not saved yet. MeetingLens keeps trying. \(problem)")
            }
            if let problem = model.sync.problem { Notice(text: problem) }
        }
        .padding(model.library.saveProblem == nil && model.sync.problem == nil ? 0 : 10)
    }
}

private struct EmptyList: View {
    let symbol: String
    let title: String
    let text: String

    var body: some View {
        VStack(spacing: 6) {
            Image(systemName: symbol).font(.title2).foregroundStyle(Color.softText).padding(.bottom, 4).accessibilityHidden(true)
            Text(title).font(.headline)
            Text(text).font(.callout).foregroundStyle(Color.softText).fixedSize(horizontal: false, vertical: true)
        }
        .multilineTextAlignment(.center)
        .padding(24)
    }
}

private struct MeetingRow: View {
    let meeting: Meeting
    let line: String?
    let search: Search?

    var body: some View {
        VStack(alignment: .leading, spacing: 2) {
            HStack(spacing: 5) {
                Text(marked(meeting.displayTitle)).fontWeight(.medium).lineLimit(1)
                Spacer(minLength: 0)
                if meeting.notes != nil {
                    Image(systemName: "text.badge.checkmark").font(.caption).foregroundStyle(Color.softText)
                        .help("Has notes").accessibilityLabel("Has notes")
                }
            }
            if let line {
                Text(marked(line)).font(.caption).foregroundStyle(Color.softText).lineLimit(2)
            } else {
                Text(details).font(.caption).foregroundStyle(Color.softText).lineLimit(1)
            }
        }
        .padding(.vertical, 3)
        .accessibilityElement(children: .combine)
    }

    private var details: String {
        let time = meeting.started.formatted(date: .omitted, time: .shortened)
        return meeting.status == .cutOff ? "\(time), cut off" : "\(time), \(meeting.length.lengthText.lowercased())"
    }

    private func marked(_ text: String) -> AttributedString {
        var result = AttributedString(text)
        for match in search?.matches(in: text) ?? [] {
            if let range = Range(match, in: result) { result[range].inlinePresentationIntent = .stronglyEmphasized }
        }
        return result
    }
}

private struct RecordingRow: View {
    let title: String
    let model: AppModel
    @Environment(\.backgroundProminence) private var prominence

    var body: some View {
        HStack(spacing: 8) {
            Circle().fill(prominence == .increased ? .white : Color.live).frame(width: 8, height: 8).accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 2) {
                Text(title.isEmpty ? "New meeting" : title).fontWeight(.medium).lineLimit(1)
                RecordingTime(model: model) { Text(model.recorder.state == .paused ? "Paused at \($0)" : "Recording, \($0)") }
                    .font(.caption.monospacedDigit()).foregroundStyle(Color.softText)
            }
        }
        .padding(.vertical, 3)
        .accessibilityElement(children: .combine)
    }
}

private struct UnreadableRow: View {
    let file: URL

    var body: some View {
        HStack {
            Text(file.lastPathComponent).font(.caption).lineLimit(1).truncationMode(.middle)
            Spacer()
            Button("Show in Finder", systemImage: "folder") { NSWorkspace.shared.activateFileViewerSelecting([file]) }
                .labelStyle(.iconOnly).buttonStyle(.borderless).help("Show in Finder")
        }
        .help("This file is damaged, or a newer version of MeetingLens wrote it. It was left as it is.")
    }
}
