import Foundation

/// Finds the model that belongs to the settings.
enum ModelChoice {
    enum Problem: LocalizedError, Equatable {
        case noModel
        case notSetUp
        case noKey(String)
        case notAllowed(String)
        case appleUnavailable(AppleAvailability)

        var errorDescription: String? {
            switch self {
            case .noModel: "Highlights are rules and cannot do this. Choose Apple Intelligence or your own AI service in Settings."
            case .notSetUp: "Your AI service is not set up yet. Enter its address and choose a model in Settings."
            case .noKey(let host): "\(host) needs a key. Enter it in Settings."
            case .notAllowed(let host): "You have not allowed MeetingLens to send your meetings to \(host). Press Connect in Settings to do that."
            case .appleUnavailable(let reason): reason.explanation
            }
        }
    }

    @MainActor
    static func model(for language: String, settings: AppSettings, keys: any KeyStore) throws -> any TextModel {
        switch settings.maker {
        case .highlights:
            throw Problem.noModel
        case .apple:
            let availability = AppleAvailability.current(for: language)
            guard availability == .ready else { throw Problem.appleUnavailable(availability) }
            return AppleModel()
        case .service:
            guard !settings.serviceModel.isEmpty else { throw Problem.notSetUp }
            let address = try ServiceAddress(settings.serviceAddress)
            let key = keys.key(for: address.host)
            guard !key.isEmpty || !ServicePreset.matching(settings.serviceAddress).needsKey else { throw Problem.noKey(address.host) }
            guard address.isNearby || address.host == settings.allowedHost else { throw Problem.notAllowed(address.host) }
            return ServiceModel(service: ChatService(address: address, key: key), model: settings.serviceModel)
        }
    }
}
