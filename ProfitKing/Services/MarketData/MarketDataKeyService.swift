import Foundation

/// Why saving an API key failed.
nonisolated enum MarketDataKeyError: Error, Equatable, Sendable {
    /// The key was blank.
    case empty
    /// The provider refused the key, or couldn't be reached to check it.
    case rejected(MarketDataError)
    /// The Keychain wouldn't store it.
    case storageFailed
}

/// Saves, checks and removes the user's market-data API keys.
nonisolated protocol MarketDataKeyService: Sendable {
    /// Whether a key is saved for `provider`.
    func hasKey(for provider: MarketDataProvider) -> Bool
    /// Checks the key with the provider, then saves it. Leading and trailing spaces are ignored.
    func save(_ key: String, for provider: MarketDataProvider) async throws(MarketDataKeyError)
    /// Deletes the saved key.
    func remove(for provider: MarketDataProvider) throws(MarketDataKeyError)
}

/// Checks keys against Finnhub and Polygon and keeps them in an `APIKeyStore` (the Keychain).
nonisolated struct ValidatingMarketDataKeyService: MarketDataKeyService {
    private let store: any APIKeyStore
    private let http: any HTTPClient

    init(store: any APIKeyStore, http: any HTTPClient = URLSessionHTTPClient()) {
        self.store = store
        self.http = http
    }

    func hasKey(for provider: MarketDataProvider) -> Bool {
        store.key(for: provider) != nil
    }

    func save(_ key: String, for provider: MarketDataProvider) async throws(MarketDataKeyError) {
        let trimmed = key.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { throw .empty }
        do {
            switch provider {
            case .finnhub: try await FinnhubClient(apiKey: trimmed, http: http).validateKey()
            case .polygon: try await PolygonClient(apiKey: trimmed, http: http).validateKey()
            }
        } catch {
            throw .rejected(error)
        }
        do {
            try store.save(trimmed, for: provider)
        } catch {
            throw .storageFailed
        }
    }

    func remove(for provider: MarketDataProvider) throws(MarketDataKeyError) {
        do {
            try store.delete(for: provider)
        } catch {
            throw .storageFailed
        }
    }
}
