import Foundation

/// What the person has chosen.
@MainActor @Observable
final class AppSettings {
    /// Who writes the notes.
    enum Maker: String, CaseIterable, Identifiable {
        case highlights, apple, service

        var id: String { rawValue }

        var name: String {
            switch self {
            case .highlights: "Highlights"
            case .apple: "Apple Intelligence"
            case .service: "My own AI service"
            }
        }
    }

    private let defaults: UserDefaults

    var maker: Maker { didSet { defaults.set(maker.rawValue, forKey: "maker") } }
    /// The address and model of the person's own AI service. Its key is in the keychain.
    var serviceAddress: String { didSet { defaults.set(serviceAddress, forKey: "serviceAddress") } }
    var serviceModel: String { didSet { defaults.set(serviceModel, forKey: "serviceModel") } }
    var makesNotesByItself: Bool { didSet { defaults.set(makesNotesByItself, forKey: "makesNotesByItself") } }

    /// Such as `en_US`. Empty until the languages of this Mac are known.
    var language: String { didSet { defaults.set(language, forKey: "language") } }
    /// Nil for the one that macOS uses.
    var microphone: String? { didSet { defaults.set(microphone, forKey: "microphone") } }
    var shortcut: Shortcut? { didSet { defaults.set(shortcut.flatMap { try? JSONEncoder().encode($0) }, forKey: "shortcut") } }

    var folder: URL? { didSet { defaults.set(folder?.path, forKey: "folder") } }
    var retention: Retention { didSet { defaults.set(retention.rawValue, forKey: "retention") } }
    var showsMenuBarIcon: Bool { didSet { defaults.set(showsMenuBarIcon, forKey: "showsMenuBarIcon") } }

    var hasSeenWelcome: Bool { didSet { defaults.set(hasSeenWelcome, forKey: "hasSeenWelcome") } }
    /// Has read that other people have to know about the notes.
    var hasSeenConsent: Bool { didSet { defaults.set(hasSeenConsent, forKey: "hasSeenConsent") } }
    /// See `Access.tried`.
    var triedMeetings: [Meeting.ID] { didSet { defaults.set(triedMeetings.map(\.uuidString), forKey: "triedMeetings") } }

    /// `standardMaker`: who writes the notes until the person decides.
    init(defaults: UserDefaults, standardMaker: Maker) {
        self.defaults = defaults
        maker = defaults.string(forKey: "maker").flatMap(Maker.init) ?? standardMaker
        serviceAddress = defaults.string(forKey: "serviceAddress") ?? ServicePreset.openRouter.address
        serviceModel = defaults.string(forKey: "serviceModel") ?? ""
        makesNotesByItself = defaults.bool(forKey: "makesNotesByItself")
        language = defaults.string(forKey: "language") ?? ""
        microphone = defaults.string(forKey: "microphone")
        shortcut = defaults.data(forKey: "shortcut").flatMap { try? JSONDecoder().decode(Shortcut.self, from: $0) }
        folder = defaults.string(forKey: "folder").map { URL(filePath: $0, directoryHint: .isDirectory) }
        retention = Retention(rawValue: defaults.integer(forKey: "retention")) ?? .forever
        showsMenuBarIcon = defaults.object(forKey: "showsMenuBarIcon") as? Bool ?? true
        hasSeenWelcome = defaults.bool(forKey: "hasSeenWelcome")
        hasSeenConsent = defaults.bool(forKey: "hasSeenConsent")
        triedMeetings = (defaults.stringArray(forKey: "triedMeetings") ?? []).compactMap(UUID.init)
    }
}
