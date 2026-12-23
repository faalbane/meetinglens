import SwiftUI

/// What can be done with a finished meeting.
struct MeetingMenu: View {
    let model: AppModel
    let meeting: Meeting

    var body: some View {
        Button("Copy Everything as Markdown", systemImage: "doc.on.doc") { Clipboard.copy(Export.text(of: meeting, as: .markdown)) }
        ForEach(Export.Format.allCases, id: \.self) { format in
            Button("Export as \(format.name)…", systemImage: "square.and.arrow.up") {
                ExportPanel.save(meeting, as: format, over: NSApp.keyWindow)
            }
        }
        Divider()
        Button("Delete…", systemImage: "trash", role: .destructive) { model.deleting = meeting }
            .disabled(model.session.meeting == meeting.id)
    }
}
