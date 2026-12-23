import Foundation

/// Where an AI service is reached, for example `https://openrouter.ai/api/v1`. Only addresses that
/// keep the transcript private on its way are accepted.
struct ServiceAddress: Equatable, Sendable {
    enum Problem: LocalizedError, Equatable {
        case notAnAddress, notEncrypted, hasExtras

        var errorDescription: String? {
            switch self {
            case .notAnAddress: "That is not a web address. It looks like https://example.com/v1."
            case .notEncrypted: "Use an address that starts with https. Plain http is only for this Mac and your local network, because others could read along."
            case .hasExtras: "Leave out the name, password and everything after a question mark. The key has its own field."
            }
        }
    }

    let base: URL
    /// What the person is shown next to every button that sends something.
    let host: String
    /// True when nothing leaves the building.
    let isNearby: Bool

    init(_ text: String) throws(Problem) {
        var text = text.trimmingCharacters(in: .whitespacesAndNewlines)
        if !text.contains("://") {
            let host = text.prefix { !"/:".contains($0) }
            text = (Self.isNearby(String(host)) ? "http://" : "https://") + text
        }
        guard var parts = URLComponents(string: text), let scheme = parts.scheme?.lowercased(), ["http", "https"].contains(scheme),
              let host = parts.host, !host.isEmpty else { throw .notAnAddress }
        guard parts.user == nil, parts.password == nil, parts.query == nil, parts.fragment == nil else { throw .hasExtras }
        isNearby = Self.isNearby(host)
        guard scheme == "https" || isNearby else { throw .notEncrypted }

        parts.scheme = scheme
        while parts.path.hasSuffix("/") { parts.path.removeLast() }
        for ending in ["/chat/completions", "/models"] where parts.path.hasSuffix(ending) { parts.path.removeLast(ending.count) }
        if parts.path.isEmpty { parts.path = "/v1" }
        guard let base = parts.url else { throw .notAnAddress }
        self.base = base
        self.host = parts.port.map { "\(host):\($0)" } ?? host
    }

    /// This Mac, or a computer on the same network.
    static func isNearby(_ host: String) -> Bool {
        let host = host.lowercased().trimmingCharacters(in: CharacterSet(charactersIn: "[]"))
        if host == "localhost" || host.hasSuffix(".localhost") || host.hasSuffix(".local") { return true }
        if host.contains(":") { return host == "::1" || host.hasPrefix("fe80:") || host.hasPrefix("fc") || host.hasPrefix("fd") }
        let numbers = host.split(separator: ".", omittingEmptySubsequences: false).map { UInt8($0) }
        guard numbers.count == 4, let a = numbers[0], let b = numbers[1], numbers[2] != nil, numbers[3] != nil else {
            // A name without a dot can only be found on the local network.
            return !host.isEmpty && !host.contains(".") && !host.allSatisfy(\.isNumber)
        }
        return a == 127 || a == 10 || a == 192 && b == 168 || a == 172 && (16...31).contains(b) || a == 169 && b == 254
    }
}

/// Services that need no typing.
enum ServicePreset: String, CaseIterable, Identifiable {
    case openRouter, ollama, lmStudio, custom

    var id: String { rawValue }

    var name: String {
        switch self {
        case .openRouter: "OpenRouter"
        case .ollama: "Ollama on this Mac"
        case .lmStudio: "LM Studio on this Mac"
        case .custom: "Another address"
        }
    }

    var address: String {
        switch self {
        case .openRouter: "https://openrouter.ai/api/v1"
        case .ollama: "http://localhost:11434/v1"
        case .lmStudio: "http://localhost:1234/v1"
        case .custom: ""
        }
    }

    var needsKey: Bool { self == .openRouter }

    static func matching(_ address: String) -> ServicePreset {
        allCases.first { $0.address == address } ?? .custom
    }
}
