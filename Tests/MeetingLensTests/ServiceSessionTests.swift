import Foundation
import Testing
@testable import MeetingLens

struct ServiceSessionTests {
    /// An earlier app left whole requests, key included, in ~/Library/Caches.
    @Test func nothingFromARequestIsKept() {
        let configuration = ServiceSession.shared.configuration
        #expect(configuration.urlCache == nil)
        #expect(configuration.requestCachePolicy == .reloadIgnoringLocalAndRemoteCacheData)
        #expect(configuration.httpCookieStorage == nil)
        #expect(configuration.httpCookieAcceptPolicy == .never)
        #expect(!configuration.httpShouldSetCookies)
        #expect(configuration.urlCredentialStorage == nil)
    }
}
