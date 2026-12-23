import AppKit
import UniformTypeIdentifiers

/// Text on its way to other apps.
@MainActor
enum Clipboard {
    static func copy(_ text: String) {
        NSPasteboard.general.clearContents()
        NSPasteboard.general.setString(text, forType: .string)
    }
}

/// Saves a meeting as a file where the person wants it.
@MainActor
enum ExportPanel {
    static func save(_ meeting: Meeting, as format: Export.Format, over window: NSWindow?) {
        let panel = NSSavePanel()
        panel.nameFieldStringValue = "\(meeting.started.fileDate) \(meeting.displayTitle.asFileName).\(format.fileExtension)"
        panel.allowedContentTypes = [UTType(filenameExtension: format.fileExtension) ?? .plainText]
        panel.canCreateDirectories = true
        let save = { (answer: NSApplication.ModalResponse) in
            guard answer == .OK, let file = panel.url else { return }
            do {
                try Data(Export.text(of: meeting, as: format).utf8).write(to: file, options: .atomic)
            } catch {
                NSAlert(error: error).runModal()
            }
        }
        if let window { panel.beginSheetModal(for: window, completionHandler: save) } else { save(panel.runModal()) }
    }
}
