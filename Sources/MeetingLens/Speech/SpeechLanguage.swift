import Foundation
import Speech

/// A language that can be written down on this Mac.
struct SpeechLanguage: Identifiable, Equatable, Sendable {
    /// Such as `en_US`.
    let id: String
    let name: String
    /// Its model is on this Mac already.
    let isInstalled: Bool

    init(_ locale: Locale, isInstalled: Bool) {
        id = locale.identifier
        name = Self.name(of: locale)
        self.isInstalled = isInstalled
    }

    /// All of them by name, the ones this Mac is set to first.
    static func all() async -> [SpeechLanguage] {
        let installed = await SpeechTranscriber.installedLocales
        let supported = await SpeechTranscriber.supportedLocales
        var own: [String] = []
        for locale in [Locale.current] + Locale.preferredLanguages.map(Locale.init) {
            if let match = await SpeechTranscriber.supportedLocale(equivalentTo: locale), !own.contains(match.identifier) { own.append(match.identifier) }
        }
        return sorted(supported.map { locale in SpeechLanguage(locale, isInstalled: installed.contains { $0.matches(locale) }) }, own: own)
    }

    static func sorted(_ languages: [SpeechLanguage], own: [String]) -> [SpeechLanguage] {
        func rank(_ language: SpeechLanguage) -> Int { own.firstIndex(of: language.id) ?? own.count }
        return languages.sorted {
            rank($0) != rank($1) ? rank($0) < rank($1) : $0.name.localizedStandardCompare($1.name) == .orderedAscending
        }
    }

    static func isInstalled(_ locale: Locale) async -> Bool {
        await SpeechTranscriber.installedLocales.contains { $0.matches(locale) }
    }

    static func name(of locale: Locale) -> String {
        Locale.current.localizedString(forIdentifier: locale.identifier) ?? locale.identifier
    }
}

private extension Locale {
    func matches(_ other: Locale) -> Bool { identifier(.bcp47) == other.identifier(.bcp47) }
}
