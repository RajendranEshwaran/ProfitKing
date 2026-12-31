import CryptoKit
import Foundation
import Testing
@testable import ProfitKing

/// A Keychain service name no other test or the app uses.
private func uniqueService() -> String { "com.profitking.tests.\(UUID().uuidString)" }

struct DeviceBoundCipherTests {
    private let service = uniqueService()

    private func removeDeviceKey() { try? KeychainItems(service: service).delete("device-key") }

    @Test func decryptsWhatItEncrypted() throws {
        defer { removeDeviceKey() }
        let secret = Data("secret".utf8)
        let encrypted = try DeviceBoundCipher(service: service).encrypt(secret, context: "finnhub")

        #expect(encrypted.range(of: secret) == nil)
        // A new instance, as after a relaunch.
        #expect(try DeviceBoundCipher(service: service).decrypt(encrypted, context: "finnhub") == secret)
    }

    @Test func sameSecretEncryptsDifferentlyEachTime() throws {
        defer { removeDeviceKey() }
        let cipher = DeviceBoundCipher(service: service)
        let first = try cipher.encrypt(Data("secret".utf8), context: "a")
        #expect(try cipher.encrypt(Data("secret".utf8), context: "a") != first)
    }

    @Test func refusesAnotherContextOrChangedData() throws {
        defer { removeDeviceKey() }
        let cipher = DeviceBoundCipher(service: service)
        var encrypted = try cipher.encrypt(Data("secret".utf8), context: "finnhub")

        #expect(throws: APIKeyStoreError.decryptionFailed) { try cipher.decrypt(encrypted, context: "polygon") }
        encrypted[encrypted.count - 1] ^= 1
        #expect(throws: APIKeyStoreError.decryptionFailed) { try cipher.decrypt(encrypted, context: "finnhub") }
    }

    @Test func replacesAnUnreadableDeviceKey() throws {
        defer { removeDeviceKey() }
        try KeychainItems(service: service).save(Data("broken".utf8), for: "device-key")
        let cipher = DeviceBoundCipher(service: service)
        let encrypted = try cipher.encrypt(Data("secret".utf8), context: "a")
        #expect(try cipher.decrypt(encrypted, context: "a") == Data("secret".utf8))
    }
}

struct KeychainAPIKeyStoreTests {
    private let service = uniqueService()

    private func cleanUp() {
        for provider in MarketDataProvider.allCases { try? KeychainItems(service: service).delete(provider.rawValue) }
        try? KeychainItems(service: "\(service).encryption").delete("device-key")
    }

    @Test func savesReplacesAndDeletes() throws {
        defer { cleanUp() }
        let store = KeychainAPIKeyStore(service: service)

        #expect(store.key(for: .finnhub) == nil)
        try store.save("first", for: .finnhub)
        #expect(store.key(for: .finnhub) == "first")
        try store.save("second", for: .finnhub)
        #expect(store.key(for: .finnhub) == "second")
        #expect(store.key(for: .polygon) == nil)
        try store.delete(for: .finnhub)
        #expect(store.key(for: .finnhub) == nil)
        try store.delete(for: .finnhub)
    }

    @Test func keychainHoldsOnlyEncryptedData() throws {
        defer { cleanUp() }
        try KeychainAPIKeyStore(service: service).save("plain-key", for: .finnhub)
        let stored = try #require(try KeychainItems(service: service).data(for: "finnhub"))
        #expect(stored.range(of: Data("plain-key".utf8)) == nil)
    }

    @Test func unencryptedKeyFromAnOlderVersionIsIgnoredThenReplaced() throws {
        defer { cleanUp() }
        try KeychainItems(service: service).save(Data("old-plain-key".utf8), for: "finnhub")
        let store = KeychainAPIKeyStore(service: service)

        #expect(store.key(for: .finnhub) == nil)
        APIKeyProvisioner(store: store, infoDictionary: ["FinnhubAPIKey": "new"]).provision()
        #expect(store.key(for: .finnhub) == "new")
    }
}

struct APIKeyProvisionerTests {
    @Test func savesTrimmedKeysFromTheBuild() {
        let store = InMemoryAPIKeyStore()
        APIKeyProvisioner(store: store, infoDictionary: ["FinnhubAPIKey": " f1 \n", "PolygonAPIKey": "p1"]).provision()
        #expect(store.key(for: .finnhub) == "f1")
        #expect(store.key(for: .polygon) == "p1")
    }

    @Test func replacesChangedKeysAndDeletesBlankOnes() {
        let store = InMemoryAPIKeyStore([.finnhub: "old", .polygon: "old"])
        APIKeyProvisioner(store: store, infoDictionary: ["FinnhubAPIKey": "new", "PolygonAPIKey": " "]).provision()
        #expect(store.key(for: .finnhub) == "new")
        #expect(store.key(for: .polygon) == nil)
    }

    @Test func appInfoPlistHasAnEntryForEveryProvider() {
        for provider in MarketDataProvider.allCases {
            let value = Bundle.main.infoDictionary?[APIKeyProvisioner.infoPlistKey(for: provider)] as? String
            // A Bool, so a failure never prints a real key.
            let isFilledIn = value.map { !$0.contains("$(") } ?? false
            #expect(isFilledIn)
        }
    }
}
