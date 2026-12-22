import Foundation
import Security

/// Why reading or writing an API key failed.
nonisolated enum APIKeyStoreError: Error, Equatable, Sendable {
    /// The Keychain returned this `OSStatus`.
    case keychain(OSStatus)
}

/// Where the user's market-data API keys are kept.
nonisolated protocol APIKeyStore: Sendable {
    /// The saved key, or nil if there is none.
    func key(for provider: MarketDataProvider) -> String?
    /// Saves or replaces the key.
    func save(_ key: String, for provider: MarketDataProvider) throws(APIKeyStoreError)
    /// Deletes the key. Deleting a missing key is not an error.
    func delete(for provider: MarketDataProvider) throws(APIKeyStoreError)
}

/// Keeps API keys in the iOS Keychain.
///
/// Keys are readable only after the first unlock since boot and never leave this device:
/// they aren't synced to iCloud Keychain or restored to another phone from a backup.
nonisolated struct KeychainAPIKeyStore: APIKeyStore {
    private let service: String

    /// - Parameter service: Keychain service name. Tests pass their own so they don't touch real keys.
    init(service: String = "com.profitking.market-data-keys") {
        self.service = service
    }

    func key(for provider: MarketDataProvider) -> String? {
        var query = baseQuery(for: provider)
        query[kSecReturnData as String] = true
        query[kSecMatchLimit as String] = kSecMatchLimitOne
        var result: CFTypeRef?
        guard SecItemCopyMatching(query as CFDictionary, &result) == errSecSuccess,
              let data = result as? Data,
              let key = String(data: data, encoding: .utf8),
              !key.isEmpty else { return nil }
        return key
    }

    func save(_ key: String, for provider: MarketDataProvider) throws(APIKeyStoreError) {
        let data = Data(key.utf8)
        let attributes: [String: Any] = [
            kSecValueData as String: data,
            kSecAttrAccessible as String: kSecAttrAccessibleAfterFirstUnlockThisDeviceOnly,
        ]
        let updateStatus = SecItemUpdate(baseQuery(for: provider) as CFDictionary, attributes as CFDictionary)
        if updateStatus == errSecSuccess { return }
        guard updateStatus == errSecItemNotFound else { throw .keychain(updateStatus) }

        var item = baseQuery(for: provider)
        item.merge(attributes) { _, new in new }
        let addStatus = SecItemAdd(item as CFDictionary, nil)
        guard addStatus == errSecSuccess else { throw .keychain(addStatus) }
    }

    func delete(for provider: MarketDataProvider) throws(APIKeyStoreError) {
        let status = SecItemDelete(baseQuery(for: provider) as CFDictionary)
        guard status == errSecSuccess || status == errSecItemNotFound else { throw .keychain(status) }
    }

    private func baseQuery(for provider: MarketDataProvider) -> [String: Any] {
        [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: service,
            kSecAttrAccount as String: provider.rawValue,
        ]
    }
}
