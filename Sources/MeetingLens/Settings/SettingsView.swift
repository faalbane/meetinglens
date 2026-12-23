import SwiftUI

/// The settings window.
struct SettingsView: View {
    let model: AppModel
    let shortcut: RecordingShortcut

    var body: some View {
        @Bindable var settings = model.settings
        Form {
            NotesSettings(model: model)
            Section("Recording") {
                LanguagePicker(model: model)
                MicrophonePicker(model: model)
                LabeledContent("Start and stop with a shortcut") {
                    ShortcutField(shortcut: $settings.shortcut, isTaken: shortcut.isTaken)
                }
            }
            FileSettings(model: model)
            Section("General") {
                Toggle("Show MeetingLens in the menu bar", isOn: $settings.showsMenuBarIcon)
                LaunchAtLoginToggle()
            }
            Section("MeetingLens Pro") {
                #if APPSTORE
                PurchaseSection(purchase: model.plan.unlock)
                #else
                LicenseSection(license: model.plan.unlock)
                #endif
            }
            Section { NextUpFooter() }
        }
        .formStyle(.grouped)
        .tint(.you)
        .frame(width: 520, height: 640)
    }
}

/// Who writes the notes.
private struct NotesSettings: View {
    let model: AppModel

    var body: some View {
        @Bindable var settings = model.settings
        Section {
            Picker("Notes are written by", selection: $settings.maker) {
                ForEach(AppSettings.Maker.allCases) { Text($0.name).tag($0) }
            }
            switch settings.maker {
            case .highlights: explanation("Simple rules pick the sentences that matter: promises, decisions, open questions, numbers and dates. No AI. Promises, decisions and questions are found in English meetings only.")
            case .apple: AppleSettings(model: model)
            case .service: ServiceSettings(setup: model.service, settings: settings)
            }
            Toggle("Make notes as soon as a meeting ends", isOn: $settings.makesNotesByItself)
        } header: {
            Text("Notes")
        }
    }

    private func explanation(_ text: String) -> some View {
        Text(text).font(.callout).foregroundStyle(Color.softText).fixedSize(horizontal: false, vertical: true)
    }
}

/// Whether Apple Intelligence can be used, and what to do when it cannot.
private struct AppleSettings: View {
    let model: AppModel
    @State private var availability = AppleAvailability.ready

    var body: some View {
        HStack(alignment: .firstTextBaseline) {
            if availability == .ready {
                Label { Text("Works on this Mac. Nothing leaves it.") } icon: { Image(systemName: "checkmark.circle.fill").foregroundStyle(Color.you) }
                    .font(.callout)
            } else {
                ProblemText(availability.explanation).fixedSize(horizontal: false, vertical: true)
            }
            Spacer()
            if let page = availability.settings {
                Button("Open System Settings") { NSWorkspace.shared.open(page) }
            }
        }
        // It may have been turned on in System Settings meanwhile.
        .task(id: model.settings.language) { check() }
        .onReceive(NotificationCenter.default.publisher(for: NSApplication.didBecomeActiveNotification)) { _ in check() }
    }

    private func check() { availability = model.apple(model.settings.language) }
}

private struct FileSettings: View {
    let model: AppModel
    /// Waits for a yes, because some meetings would go to the Trash now.
    @State private var proposed: Retention?

    var body: some View {
        Section {
            LabeledContent("Save every meeting to a folder") {
                HStack {
                    if let folder = model.settings.folder, model.plan.access.allowsFolder {
                        Text(folder.lastPathComponent).foregroundStyle(Color.softText).lineLimit(1).truncationMode(.middle).help(folder.path)
                        Button("Stop") { model.saveCopies(in: nil) }
                    }
                    Button("Choose…", action: chooseFolder)
                }
            }
            Picker("Delete old meetings", selection: retention) {
                ForEach(Retention.allCases) { Text($0.name).tag($0) }
            }
        } header: {
            Text("Files")
        } footer: {
            Text("The folder gets a Markdown file for each meeting, with notes and transcript. Deleted meetings go to the Trash.")
                .font(.callout).foregroundStyle(Color.softText)
        }
        .alert("Move \(count) \(count == 1 ? "meeting" : "meetings") to the Trash now?", isPresented: isAsking, presenting: proposed) { new in
            Button("Move to Trash", role: .destructive) { model.keepMeetings(new) }
            Button("Cancel", role: .cancel) {}
        } message: { _ in
            Text("That is how many are older already.")
        }
    }

    private var retention: Binding<Retention> {
        Binding { model.settings.retention } set: { new in
            if new.expired(model.library.meetings, now: .now).isEmpty { model.keepMeetings(new) } else { proposed = new }
        }
    }

    private var isAsking: Binding<Bool> { Binding { proposed != nil } set: { if !$0 { proposed = nil } } }

    private var count: Int { proposed?.expired(model.library.meetings, now: .now).count ?? 0 }

    private func chooseFolder() {
        guard model.plan.access.allowsFolder else { return model.offerPro() }
        let panel = NSOpenPanel()
        panel.canChooseDirectories = true
        panel.canChooseFiles = false
        panel.canCreateDirectories = true
        panel.prompt = "Choose"
        if panel.runModal() == .OK, let folder = panel.url { model.saveCopies(in: folder) }
    }
}
