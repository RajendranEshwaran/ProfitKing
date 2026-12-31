import Foundation
import os

/// Copies the API keys the app was built with into the encrypted `APIKeyStore`.
///
/// The keys come from `Config/Secrets.xcconfig` through Info.plist. Run it once at launch.
/// The store ends up matching the build: a changed key is replaced, and a blank one is deleted.
nonisolated struct APIKeyProvisioner: Sendable {
    private static let logger = Logger(subsystem: "com.profitking", category: "APIKeyProvisioner")
    private let store: any APIKeyStore
    private let configuredKeys: [MarketDataProvider: String]

    /// - Parameters:
    ///   - store: Where the keys are saved.
    ///   - infoDictionary: The app's Info.plist values.
    init(store: any APIKeyStore, infoDictionary: [String: Any]) {
        self.store = store
        var keys: [MarketDataProvider: String] = [:]
        for provider in MarketDataProvider.allCases {
            let value = infoDictionary[Self.infoPlistKey(for: provider)] as? String ?? ""
            let key = value.trimmingCharacters(in: .whitespacesAndNewlines)
            if !key.isEmpty { keys[provider] = key }
        }
        configuredKeys = keys
    }

    /// Updates the store. A failure is logged, without the key, and tried again on the next launch.
    func provision() {
        for provider in MarketDataProvider.allCases {
            do {
                if let key = configuredKeys[provider] {
                    guard store.key(for: provider) != key else { continue }
                    try store.save(key, for: provider)
                } else {
                    try store.delete(for: provider)
                }
            } catch {
                Self.logger.error("Couldn't update the \(provider.rawValue, privacy: .public) key: \(String(describing: error), privacy: .public)")
            }
        }
    }

    /// The Info.plist entry that holds the provider's key.
    static func infoPlistKey(for provider: MarketDataProvider) -> String {
        switch provider {
        case .finnhub: "FinnhubAPIKey"
        case .polygon: "PolygonAPIKey"
        }
    }
}
