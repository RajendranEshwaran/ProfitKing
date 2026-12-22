import Foundation
import Observation

/// Latest quotes for a set of symbols, kept current from the live price stream.
/// ViewModels own one and call `follow(_:)` from a view's `.task`.
@Observable
@MainActor
final class LiveQuotes {
    private(set) var quotes: [String: Quote] = [:]
    /// True after the first load finished, even if it returned nothing.
    private(set) var hasLoaded = false

    private let marketData: any MarketDataService

    init(marketData: any MarketDataService) {
        self.marketData = marketData
    }

    /// Loads quotes for `symbols` once, without following live prices.
    func load(_ symbols: [String]) async {
        guard !symbols.isEmpty else {
            hasLoaded = true
            return
        }
        if let loaded = try? await marketData.quotes(for: symbols) {
            for quote in loaded {
                quotes[quote.symbol] = quote
            }
        }
        hasLoaded = true
    }

    /// Loads quotes, then applies live prices until the calling task is cancelled.
    func follow(_ symbols: [String]) async {
        await load(symbols)
        guard !symbols.isEmpty else { return }
        for await tick in marketData.priceStream(for: symbols) {
            if let quote = quotes[tick.symbol] {
                quotes[tick.symbol] = quote.updating(price: tick.price, at: tick.date)
            }
        }
    }
}
