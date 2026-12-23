import Foundation

/// How the app talks to the person's own AI service. These requests carry the key and what was said
/// in a meeting, so nothing about them may be written to disk: no cache, no cookies, no credentials.
enum ServiceSession {
    static let shared = URLSession(configuration: configuration, delegate: RedirectGuard(), delegateQueue: nil)

    private static var configuration: URLSessionConfiguration {
        let configuration = URLSessionConfiguration.ephemeral
        configuration.urlCache = nil
        configuration.requestCachePolicy = .reloadIgnoringLocalAndRemoteCacheData
        configuration.httpCookieStorage = nil
        configuration.httpCookieAcceptPolicy = .never
        configuration.httpShouldSetCookies = false
        configuration.urlCredentialStorage = nil
        // A model that runs on this Mac can take minutes to load before it says anything.
        configuration.timeoutIntervalForRequest = 180
        return configuration
    }
}

/// The text goes to the host the person was shown and nowhere else.
private final class RedirectGuard: NSObject, URLSessionTaskDelegate {
    func urlSession(_ session: URLSession, task: URLSessionTask, willPerformHTTPRedirection response: HTTPURLResponse,
                    newRequest request: URLRequest) async -> URLRequest? { nil }
}
