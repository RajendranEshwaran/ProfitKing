#if DEBUG
import Foundation

/// Key service for Previews: Finnhub shows as saved, saving always succeeds, nothing touches the Keychain.
nonisolated struct PreviewMarketDataKeyService: MarketDataKeyService {
    func hasKey(for provider: MarketDataProvider) -> Bool { provider == .finnhub }
    func save(_ key: String, for provider: MarketDataProvider) async throws(MarketDataKeyError) {}
    func remove(for provider: MarketDataProvider) throws(MarketDataKeyError) {}
}
#endif
