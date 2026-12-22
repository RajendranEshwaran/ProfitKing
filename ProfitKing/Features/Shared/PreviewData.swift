#if DEBUG
import Foundation

/// Sample data for SwiftUI Previews only. Not compiled into release builds.
@MainActor
enum PreviewData {
    static let watchlist: [WatchlistEntry] = [
        WatchlistEntry(symbol: "NVDA", name: "NVIDIA Corp", exchange: "NASDAQ", addedAt: .now.addingTimeInterval(-86_400 * 9)),
        WatchlistEntry(symbol: "AAPL", name: "Apple Inc", exchange: "NASDAQ", addedAt: .now.addingTimeInterval(-86_400 * 8)),
        WatchlistEntry(symbol: "TSLA", name: "Tesla Inc", exchange: "NASDAQ", addedAt: .now.addingTimeInterval(-86_400 * 7)),
        WatchlistEntry(symbol: "MSFT", name: "Microsoft Corp", exchange: "NASDAQ", addedAt: .now.addingTimeInterval(-86_400 * 6)),
        WatchlistEntry(symbol: "AMD", name: "Advanced Micro Devices", exchange: "NASDAQ", addedAt: .now.addingTimeInterval(-86_400 * 5)),
    ]

    static let alerts: [PriceAlert] = [
        PriceAlert(symbol: "NVDA", condition: .above, value: 143),
        PriceAlert(symbol: "TSLA", condition: .below, value: 316, repeatRule: .once),
        PriceAlert(symbol: "AAPL", condition: .percentMove, value: 3, repeatRule: .everyCrossing),
        PriceAlert(symbol: "AMD", condition: .above, value: 150, isEnabled: false),
    ]

    static var events: [AlertEvent] {
        let now = Date.now
        return [
            AlertEvent(alertID: nil, symbol: "NVDA", condition: .above, threshold: 140, triggerPrice: 140.12,
                       referencePrice: 137.48, date: now.addingTimeInterval(-1_800)),
            AlertEvent(alertID: nil, symbol: "TSLA", condition: .below, threshold: 320, triggerPrice: 319.80,
                       referencePrice: 328.06, date: now.addingTimeInterval(-7_200)),
            AlertEvent(alertID: nil, symbol: "AAPL", condition: .percentMove, threshold: 2, triggerPrice: 233.61,
                       referencePrice: 229.02, date: now.addingTimeInterval(-90_000), isRead: true),
        ]
    }

    /// An in-memory store filled with the sample watchlist, alerts and events.
    static func store(onboarded: Bool = true) -> SwiftDataStore {
        do {
            let store = try SwiftDataStore.inMemory()
            for entry in watchlist { try store.addToWatchlist(entry) }
            for alert in alerts { try store.saveAlert(alert) }
            for event in events { try store.recordEvent(event) }
            var preferences = try store.preferences()
            preferences.hasCompletedOnboarding = onboarded
            preferences.recentSearches = ["AMD", "PLTR", "COIN"]
            try store.savePreferences(preferences)
            return store
        } catch {
            preconditionFailure("Preview store failed: \(error)")
        }
    }
}
#endif
