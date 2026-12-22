import Foundation

/// Why a market-data request failed.
nonisolated enum MarketDataError: Error, Equatable, Sendable {
    case unknownSymbol(String)
    case networkUnavailable
}

/// Prices, charts and symbol search. Implementations that talk to a server must be actors
/// (the real ones: a Finnhub WebSocket actor for live trades, a Polygon REST actor for charts).
protocol MarketDataService: Sendable {
    /// Name shown as the data source, as "Finnhub".
    var providerName: String { get }

    /// Latest quotes. Unknown symbols are left out.
    func quotes(for symbols: [String]) async throws(MarketDataError) -> [Quote]

    /// Price history for a chart, oldest point first.
    func history(for symbol: String, range: ChartRange) async throws(MarketDataError) -> [PricePoint]

    /// Symbols whose ticker or company name matches `query`.
    func search(_ query: String) async throws(MarketDataError) -> [SymbolMatch]

    /// Live prices for `symbols` until the stream's consumer stops listening.
    func priceStream(for symbols: [String]) -> AsyncStream<PriceTick>
}
