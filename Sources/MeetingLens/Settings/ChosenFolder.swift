import Foundation

/// Remembers a folder that the person chose. The App Store version runs in a sandbox. There the path is
/// not enough after a restart: only a bookmark from macOS opens the folder again.
enum ChosenFolder {
    static func save(_ folder: URL?, in defaults: UserDefaults) {
        defaults.set(folder?.path, forKey: "folder")
        #if APPSTORE
        defaults.set(folder.flatMap { try? $0.bookmarkData(options: .withSecurityScope) }, forKey: "folderBookmark")
        #endif
    }

    static func load(from defaults: UserDefaults) -> URL? {
        #if APPSTORE
        var isOld = false
        if let bookmark = defaults.data(forKey: "folderBookmark"),
           let folder = try? URL(resolvingBookmarkData: bookmark, options: .withSecurityScope, bookmarkDataIsStale: &isOld),
           folder.startAccessingSecurityScopedResource() { // until the app quits
            if isOld { save(folder, in: defaults) }
            return folder
        }
        #endif
        // Without the right to open it, saving a copy fails and says so.
        return defaults.string(forKey: "folder").map { URL(filePath: $0, directoryHint: .isDirectory) }
    }
}
