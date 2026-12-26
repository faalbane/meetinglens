import Foundation
import Security
import Synchronization

/// Where the key for the person's own AI service is kept.
protocol KeyStore: Sendable {
    func key(for host: String) -> String
    /// An empty key removes it.
    func save(_ key: String, for host: String) throws
}

/// The login keychain of this Mac. The key is not synced to other devices.
struct Keychain: KeyStore {
    struct Failure: LocalizedError {
        let status: OSStatus

        var errorDescription: String? {
            "The key could not be saved in your keychain. \(SecCopyErrorMessageString(status, nil) as String? ?? "Error \(status).")"
        }
    }

    #if APPSTORE
    /// Its own name. macOS would ask for a password before one version may read what the other has saved.
    private let service = "MeetingLens AI service (App Store)"
    #else
    private let service = "MeetingLens AI service"
    #endif

    func key(for host: String) -> String {
        var query = query(for: host)
        query[kSecReturnData] = true
        var result: CFTypeRef?
        guard SecItemCopyMatching(query as CFDictionary, &result) == errSecSuccess, let data = result as? Data else { return "" }
        return String(decoding: data, as: UTF8.self)
    }

    func save(_ key: String, for host: String) throws {
        let query = query(for: host)
        let removed = SecItemDelete(query as CFDictionary)
        guard removed == errSecSuccess || removed == errSecItemNotFound else { throw Failure(status: removed) }
        guard !key.isEmpty else { return }
        var item = query
        item[kSecValueData] = Data(key.utf8)
        item[kSecAttrLabel] = "MeetingLens key for \(host)"
        item[kSecAttrAccessible] = kSecAttrAccessibleWhenUnlockedThisDeviceOnly
        let added = SecItemAdd(item as CFDictionary, nil)
        guard added == errSecSuccess else { throw Failure(status: added) }
    }

    private func query(for host: String) -> [CFString: Any] {
        [kSecClass: kSecClassGenericPassword, kSecAttrService: service, kSecAttrAccount: host, kSecAttrSynchronizable: false]
    }
}

/// Forgets everything when the app quits. For the demo and for tests.
final class KeysInMemory: KeyStore {
    private let keys = Mutex<[String: String]>([:])

    func key(for host: String) -> String { keys.withLock { $0[host] ?? "" } }
    func save(_ key: String, for host: String) { keys.withLock { $0[host] = key } }
}
