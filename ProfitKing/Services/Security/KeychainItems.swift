import Foundation
import Security

/// Reads and writes raw data in the iOS Keychain under one service name.
///
/// Items are readable only after the first unlock since boot and never leave this device:
/// they aren't synced to iCloud Keychain or restored to another phone from a backup.
nonisolated struct KeychainItems: Sendable {
    let service: String

    /// The item's data, or nil if there is no such item.
    func data(for account: String) throws(APIKeyStoreError) -> Data? {
        var query = baseQuery(for: account)
        query[kSecReturnData as String] = true
        query[kSecMatchLimit as String] = kSecMatchLimitOne
        var result: CFTypeRef?
        let status = SecItemCopyMatching(query as CFDictionary, &result)
        if status == errSecItemNotFound { return nil }
        guard status == errSecSuccess else { throw .keychain(status) }
        return result as? Data
    }

    /// Saves or replaces the item.
    func save(_ data: Data, for account: String) throws(APIKeyStoreError) {
        let attributes: [String: Any] = [
            kSecValueData as String: data,
            kSecAttrAccessible as String: kSecAttrAccessibleAfterFirstUnlockThisDeviceOnly,
        ]
        let updateStatus = SecItemUpdate(baseQuery(for: account) as CFDictionary, attributes as CFDictionary)
        if updateStatus == errSecSuccess { return }
        guard updateStatus == errSecItemNotFound else { throw .keychain(updateStatus) }

        var item = baseQuery(for: account)
        item.merge(attributes) { _, new in new }
        let addStatus = SecItemAdd(item as CFDictionary, nil)
        guard addStatus == errSecSuccess else { throw .keychain(addStatus) }
    }

    /// Deletes the item. Deleting a missing item is not an error.
    func delete(_ account: String) throws(APIKeyStoreError) {
        let status = SecItemDelete(baseQuery(for: account) as CFDictionary)
        guard status == errSecSuccess || status == errSecItemNotFound else { throw .keychain(status) }
    }

    private func baseQuery(for account: String) -> [String: Any] {
        [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: service,
            kSecAttrAccount as String: account,
        ]
    }
}
