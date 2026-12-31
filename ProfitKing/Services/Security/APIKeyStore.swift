import Foundation
import Security

/// Why reading or writing an API key failed.
nonisolated enum APIKeyStoreError: Error, Equatable, Sendable {
    /// The Keychain returned this `OSStatus`.
    case keychain(OSStatus)
    /// The key couldn't be encrypted.
    case encryptionFailed
    /// The stored data was changed, or was encrypted with a different key.
    case decryptionFailed
}

/// Where the app's market-data API keys are kept.
nonisolated protocol APIKeyStore: Sendable {
    /// The saved key, or nil if there is none or it can't be read.
    func key(for provider: MarketDataProvider) -> String?
    /// Saves or replaces the key.
    func save(_ key: String, for provider: MarketDataProvider) throws(APIKeyStoreError)
    /// Deletes the key. Deleting a missing key is not an error.
    func delete(for provider: MarketDataProvider) throws(APIKeyStoreError)
}

/// Keeps API keys in the iOS Keychain, encrypted. A key is decrypted each time it is read.
nonisolated struct KeychainAPIKeyStore: APIKeyStore {
    private let items: KeychainItems
    private let cipher: any SecretCipher

    /// - Parameters:
    ///   - service: Keychain service name. Tests pass their own so they don't touch real keys.
    ///   - cipher: Encrypts keys before they are stored. Defaults to `DeviceBoundCipher`.
    init(service: String = "com.profitking.market-data-keys", cipher: (any SecretCipher)? = nil) {
        items = KeychainItems(service: service)
        self.cipher = cipher ?? DeviceBoundCipher(service: "\(service).encryption")
    }

    func key(for provider: MarketDataProvider) -> String? {
        guard let encrypted = try? items.data(for: provider.rawValue),
              let data = try? cipher.decrypt(encrypted, context: provider.rawValue),
              let key = String(data: data, encoding: .utf8),
              !key.isEmpty else { return nil }
        return key
    }

    func save(_ key: String, for provider: MarketDataProvider) throws(APIKeyStoreError) {
        let encrypted = try cipher.encrypt(Data(key.utf8), context: provider.rawValue)
        try items.save(encrypted, for: provider.rawValue)
    }

    func delete(for provider: MarketDataProvider) throws(APIKeyStoreError) {
        try items.delete(provider.rawValue)
    }
}
