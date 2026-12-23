import Foundation

/// Connects the person's own AI service: address, key and the list of its models.
@MainActor @Observable
final class ServiceSetup {
    enum Connection: Equatable {
        case none
        case connecting
        case models([String])
        case failed(String)
    }

    var address: String { didSet { if address != oldValue { addressChanged() } } }
    var key: String { didSet { if key != oldValue { connection = .none } } }
    private(set) var connection = Connection.none
    /// Waits for a yes, because the text of meetings would go to this service from now on.
    var isAsking = false

    private let settings: AppSettings
    private let keys: any KeyStore

    init(settings: AppSettings, keys: any KeyStore) {
        self.settings = settings
        self.keys = keys
        address = settings.serviceAddress
        key = Self.savedKey(for: settings.serviceAddress, in: keys)
    }

    var preset: ServicePreset {
        get { .matching(address) }
        set { address = newValue.address }
    }

    /// The host that gets the text of a meeting. Nil while the address is no good.
    var host: String? { try? ServiceAddress(address).host }

    /// Asks the person first, unless the service is on this Mac or in the same building.
    func connect() async {
        if let place = try? ServiceAddress(address), !place.isNearby, place.host != settings.allowedHost {
            isAsking = true
        } else {
            await open()
        }
    }

    func allow() async {
        settings.allowedHost = host
        await open()
    }

    /// Takes the permission back and forgets the key.
    func disconnect() {
        if let host { try? keys.save("", for: host) }
        key = ""
        settings.allowedHost = nil
        settings.serviceModel = ""
        connection = .none
    }

    /// Saves the address and the key and asks the service which models it has. That request holds the
    /// key and nothing else.
    private func open() async {
        connection = .connecting
        do {
            let place = try ServiceAddress(address)
            let typed = key.trimmingCharacters(in: .whitespacesAndNewlines)
            try keys.save(typed, for: place.host)
            settings.serviceAddress = address
            let models = try await ChatService(address: place, key: typed).models()
            guard connection == .connecting else { return }
            if !models.contains(settings.serviceModel) { settings.serviceModel = models.first ?? "" }
            connection = .models(models)
        } catch {
            if connection == .connecting { connection = .failed(error.localizedDescription) }
        }
    }

    private func addressChanged() {
        key = Self.savedKey(for: address, in: keys)
        settings.serviceModel = ""
        connection = .none
    }

    private static func savedKey(for address: String, in keys: any KeyStore) -> String {
        (try? ServiceAddress(address)).map { keys.key(for: $0.host) } ?? ""
    }
}
