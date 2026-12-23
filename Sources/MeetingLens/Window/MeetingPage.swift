import SwiftUI

/// A finished meeting: its title, and the notes or the transcript below it.
struct MeetingPage: View {
    @Bindable var model: AppModel
    let meeting: Meeting
    @State private var wasCopied = false

    var body: some View {
        Group {
            switch model.page {
            case .notes: NotesPage(model: model, meeting: meeting)
            case .transcript: TranscriptPage(model: model, meeting: meeting)
            }
        }
        .safeAreaBar(edge: .bottom) {
            if meeting.hasWords { AskBar(model: model, meeting: meeting).padding(.bottom, 14) }
        }
        .navigationTitle("")
        .toolbar {
            ToolbarItem(placement: .principal) {
                Picker("Show", selection: $model.page) {
                    ForEach(AppModel.Page.allCases) { Text($0.rawValue).tag($0) }
                }
                .pickerStyle(.segmented)
                .frame(width: 200)
            }
            ToolbarItemGroup(placement: .primaryAction) {
                Button(wasCopied ? "Copied" : copyTitle, systemImage: wasCopied ? "checkmark" : "doc.on.doc", action: copy)
                    .help(copyTitle)
                Menu("More", systemImage: "ellipsis") { MeetingMenu(model: model, meeting: meeting) }
                    .menuIndicator(.hidden)
                    .tint(.primary)
                    .help("Export or delete")
            }
        }
    }

    private var copyTitle: String { "Copy the \(model.page == .notes ? "notes" : "transcript") as Markdown" }

    /// Only what is shown. The menu next to it copies everything.
    private func copy() {
        Clipboard.copy(Export.text(of: meeting, as: .markdown, parts: model.page == .notes ? .notes : .transcript))
        wasCopied = true
        Task {
            try? await Task.sleep(for: .seconds(1.5))
            wasCopied = false
        }
    }
}

/// The column that everything about a meeting is written in.
struct Column<Content: View>: View {
    @ViewBuilder let content: () -> Content

    var body: some View {
        VStack(alignment: .leading, spacing: 0, content: content)
            .frame(maxWidth: 680, alignment: .leading)
            .padding(.horizontal, 44)
            .padding(.top, 20)
            .padding(.bottom, 28)
            .frame(maxWidth: .infinity)
    }
}

/// The title and what is known about the meeting.
struct MeetingHeader: View {
    let model: AppModel
    let meeting: Meeting

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            TitleField(title: title, prompt: meeting.displayTitle)
            HStack(spacing: 16) {
                fact(meeting.started.formatted(.dateTime.weekday(.wide).month(.wide).day().hour().minute()), "calendar")
                fact(meeting.length.lengthText, "clock")
                fact(SpeechLanguage.name(of: Locale(identifier: meeting.language)), "globe")
            }
            .font(.callout)
            .foregroundStyle(Color.softText)
            if meeting.status == .cutOff {
                Notice(text: "This recording was cut off, most likely because the Mac or MeetingLens stopped. Everything up to then is here.")
                    .padding(.top, 8)
            }
        }
        .padding(.bottom, 24)
    }

    private var title: Binding<String> {
        Binding { meeting.title } set: { new in model.library.update(meeting.id) { $0.title = new } }
    }

    private func fact(_ text: String, _ symbol: String) -> some View {
        HStack(spacing: 5) {
            Image(systemName: symbol).accessibilityHidden(true)
            Text(text)
        }
        .lineLimit(1)
    }
}
