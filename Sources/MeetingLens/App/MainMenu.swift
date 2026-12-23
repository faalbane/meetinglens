import AppKit

/// The File and View menus, between the app's own menu and Edit. They are filled when they open,
/// because what they offer depends on the meeting that is shown.
@MainActor
final class MainMenu: NSObject, NSMenuDelegate {
    private let model: AppModel
    private let file = NSMenu(title: "File")
    private let view = NSMenu(title: "View")

    init(_ model: AppModel) {
        self.model = model
        super.init()
        NextUpMenu.installMainMenu { model.showSettings() }
        for (place, menu) in [(1, file), (3, view)] {
            menu.delegate = self
            let holder = NSMenuItem()
            holder.submenu = menu
            NSApp.mainMenu?.insertItem(holder, at: place)
        }
    }

    func menuNeedsUpdate(_ menu: NSMenu) {
        menu.items = menu === file ? fileItems : viewItems
    }

    private var fileItems: [NSMenuItem] {
        let new = ActionItem("New Meeting", key: "n") { [model] in
            model.newMeeting()
            model.showWindow()
        }
        return [new] + RecordingItems.items(model) + (model.shownMeeting.map(items) ?? [])
    }

    private func items(for meeting: Meeting) -> [NSMenuItem] {
        let copy = ActionItem("Copy Everything as Markdown") { Clipboard.copy(Export.text(of: meeting, as: .markdown)) }
        let exports = Export.Format.allCases.map { format in
            ActionItem("Export as \(format.name)…") { ExportPanel.save(meeting, as: format, over: NSApp.mainWindow) }
        }
        let delete = ActionItem("Delete…") { [model] in model.deleting = meeting }
        return [.separator(), copy.with("c", [.command, .shift])] + exports + [.separator(), delete.with("\u{8}", .command)]
    }

    private var viewItems: [NSMenuItem] {
        let sidebar = NSMenuItem(title: "Show or Hide Sidebar", action: #selector(NSSplitViewController.toggleSidebar(_:)), keyEquivalent: "s")
        let pages = AppModel.Page.allCases.enumerated().map { index, page in
            let item = ActionItem(page.rawValue, key: "\(index + 1)") { [model] in model.page = page }
            item.state = model.page == page ? .on : .off
            return item
        }
        let search = ActionItem("Search Meetings", key: "f") { [model] in
            model.showWindow()
            model.isSearching = true
        }
        let screen = NSMenuItem(title: "Enter Full Screen", action: #selector(NSWindow.toggleFullScreen(_:)), keyEquivalent: "f")
        return pages + [.separator(), search, .separator(), sidebar.with("s", [.command, .control]), screen.with("f", [.command, .control])]
    }
}
