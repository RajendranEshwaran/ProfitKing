import CryptoKit
import Foundation
import Security

/// Encrypts small secrets before they are stored.
nonisolated protocol SecretCipher: Sendable {
    /// - Parameter context: What the secret is for. Decrypting needs the same value,
    ///   so one stored secret can't be swapped for another.
    func encrypt(_ data: Data, context: String) throws(APIKeyStoreError) -> Data
    func decrypt(_ data: Data, context: String) throws(APIKeyStoreError) -> Data
}

/// AES-256-GCM with a key derived from a private key made on this device.
///
/// On a real device the private key lives in the Secure Enclave. The Keychain holds only a
/// wrapped reference to it, so a copied Keychain item can't be decrypted anywhere else.
/// The simulator uses an ordinary private key kept in the Keychain, because its Secure Enclave
/// support depends on the Mac it runs on.
nonisolated struct DeviceBoundCipher: SecretCipher {
    #if targetEnvironment(simulator)
    private typealias PrivateKey = P256.KeyAgreement.PrivateKey
    #else
    private typealias PrivateKey = SecureEnclave.P256.KeyAgreement.PrivateKey
    #endif

    private static let account = "device-key"
    private static let derivationInfo = Data("com.profitking.secret-cipher.v1".utf8)
    private let items: KeychainItems

    /// - Parameter service: Keychain service name that holds the device key.
    init(service: String) {
        items = KeychainItems(service: service)
    }

    func encrypt(_ data: Data, context: String) throws(APIKeyStoreError) -> Data {
        // A key that no longer loads can't decrypt anything either, so replace it.
        // A Keychain error is thrown instead: the key may be fine and just locked.
        let privateKey: PrivateKey
        if let stored = try items.data(for: Self.account), let existing = Self.restoreKey(from: stored) {
            privateKey = existing
        } else {
            privateKey = try makeKey()
        }
        do {
            let box = try AES.GCM.seal(data, using: Self.symmetricKey(from: privateKey), authenticating: Data(context.utf8))
            guard let combined = box.combined else { throw APIKeyStoreError.encryptionFailed }
            return combined
        } catch {
            throw .encryptionFailed
        }
    }

    func decrypt(_ data: Data, context: String) throws(APIKeyStoreError) -> Data {
        guard let stored = try items.data(for: Self.account),
              let privateKey = Self.restoreKey(from: stored) else { throw .decryptionFailed }
        do {
            let box = try AES.GCM.SealedBox(combined: data)
            return try AES.GCM.open(box, using: Self.symmetricKey(from: privateKey), authenticating: Data(context.utf8))
        } catch {
            throw .decryptionFailed
        }
    }

    /// The AES key: the private key agreed with its own public key, then run through HKDF.
    private static func symmetricKey(from privateKey: PrivateKey) throws -> SymmetricKey {
        try privateKey.sharedSecretFromKeyAgreement(with: privateKey.publicKey)
            .hkdfDerivedSymmetricKey(using: SHA256.self, salt: Data(), sharedInfo: derivationInfo, outputByteCount: 32)
    }

    private func makeKey() throws(APIKeyStoreError) -> PrivateKey {
        let key: PrivateKey
        do {
            key = try Self.generateKey()
        } catch {
            throw .encryptionFailed
        }
        try items.save(Self.storedForm(of: key), for: Self.account)
        return key
    }

    #if targetEnvironment(simulator)
    private static func generateKey() throws -> PrivateKey { PrivateKey() }
    private static func restoreKey(from data: Data) -> PrivateKey? { try? PrivateKey(rawRepresentation: data) }
    private static func storedForm(of key: PrivateKey) -> Data { key.rawRepresentation }
    #else
    private static func generateKey() throws -> PrivateKey {
        guard let access = SecAccessControlCreateWithFlags(
            nil, kSecAttrAccessibleAfterFirstUnlockThisDeviceOnly, .privateKeyUsage, nil
        ) else { throw APIKeyStoreError.encryptionFailed }
        return try PrivateKey(accessControl: access)
    }
    private static func restoreKey(from data: Data) -> PrivateKey? { try? PrivateKey(dataRepresentation: data) }
    private static func storedForm(of key: PrivateKey) -> Data { key.dataRepresentation }
    #endif
}
