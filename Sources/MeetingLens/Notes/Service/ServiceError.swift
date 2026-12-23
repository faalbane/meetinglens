import Foundation

/// What went wrong with the person's own AI service, and what to do about it.
enum ServiceError {
    static func explain(status: Int, message: String?, host: String) -> ModelError {
        let detail = message.map { " It said: \($0.shortened)" } ?? ""
        if status == 413 || status == 400 && message?.soundsLikeTooMuchText == true { return .tooLong }
        return switch status {
        case 300..<400: .other("\(host) wants to send your text to another address, so nothing was sent on. Check the address in Settings.")
        case 401, 403: .other("\(host) did not accept the key. Check it in Settings.\(detail)")
        case 402: .other("Your account at \(host) has no credit left. Add some there and try again.")
        case 404: .other("\(host) does not know this model or address. Choose another model in Settings.\(detail)")
        case 429: .other("\(host) gets too many requests right now, or you have reached your limit. Wait a minute and try again.")
        case 500...: .other("\(host) has a problem right now. Try again later.\(detail)")
        default: .other("\(host) could not answer (error \(status)).\(detail)")
        }
    }

    static func explain(_ error: URLError, address: ServiceAddress) -> any Error {
        let host = address.host
        return switch error.code {
        case .cancelled: CancellationError()
        case .notConnectedToInternet where !address.isNearby, .dataNotAllowed: ModelError.other("This Mac is not connected to the internet. Your transcript is safe. Try again when you are back online.")
        case .cannotConnectToHost, .cannotFindHost, .dnsLookupFailed, .notConnectedToInternet:
            address.isNearby ? ModelError.other("Nothing answers at \(host). Is the app that runs the model open?")
                : ModelError.other("\(host) cannot be reached. Check the address in Settings and your connection.")
        case .timedOut: ModelError.other("\(host) took too long to answer. Try again, or choose a faster model in Settings.")
        case .networkConnectionLost: ModelError.other("The connection to \(host) was lost in the middle of the answer. Try again.")
        case .secureConnectionFailed, .serverCertificateUntrusted, .serverCertificateHasBadDate, .serverCertificateNotYetValid,
             .serverCertificateHasUnknownRoot, .clientCertificateRejected, .appTransportSecurityRequiresSecureConnection:
            ModelError.other("The connection to \(host) is not safe, so nothing was sent.")
        default: ModelError.other("\(host) could not be reached. \(error.localizedDescription)")
        }
    }
}

private extension String {
    var shortened: String { count > 160 ? prefix(160) + "…" : self }

    var soundsLikeTooMuchText: Bool {
        ["context length", "context_length", "context window", "context size", "too long", "too many tokens", "maximum context", "exceeds the available"]
            .contains { localizedCaseInsensitiveContains($0) }
    }
}
