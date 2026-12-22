import Foundation

/// A market-data company the app can use. Each needs the user's own API key.
nonisolated enum MarketDataProvider: String, CaseIterable, Sendable {
    /// Quotes, symbol search and live trades over a WebSocket.
    case finnhub
    /// Price history for charts.
    case polygon

    var displayName: String {
        switch self {
        case .finnhub: "Finnhub"
        case .polygon: "Polygon"
        }
    }

    /// Where to sign up for a free key.
    var signupURL: URL? {
        switch self {
        case .finnhub: URL(string: "https://finnhub.io/register")
        case .polygon: URL(string: "https://polygon.io/dashboard/signup")
        }
    }
}

/// Why a market-data request failed.
nonisolated enum MarketDataError: Error, Equatable, Sendable {
    case unknownSymbol(String)
    case networkUnavailable
    /// No key saved for this provider.
    case missingAPIKey(MarketDataProvider)
    /// The provider rejected the key.
    case invalidAPIKey(MarketDataProvider)
    /// Too many requests; the free plans allow only a few per minute.
    case rateLimited(MarketDataProvider)
    /// The key's plan doesn't include this data.
    case notIncludedInPlan(MarketDataProvider)
    /// The server answered with something the app couldn't read.
    case badResponse
}

/// Prices, charts and symbol search. Implementations that talk to a server are actors
/// (`FinnhubClient`, `PolygonClient`, `FinnhubStreamHub`), combined by `LiveMarketDataService`.
nonisolated protocol MarketDataService: Sendable {
    /// Name shown as the data source, as "Finnhub · Polygon" or "Sample data".
    var providerName: String { get }

    /// True for real market data, false for the sample stand-in.
    var isLive: Bool { get }

    /// Latest quotes. Unknown symbols are left out.
    func quotes(for symbols: [String]) async throws(MarketDataError) -> [Quote]

    /// Price history for a chart, oldest point first.
    func history(for symbol: String, range: ChartRange) async throws(MarketDataError) -> [PricePoint]

    /// Symbols whose ticker or company name matches `query`.
    func search(_ query: String) async throws(MarketDataError) -> [SymbolMatch]

    /// Live prices for `symbols` until the stream's consumer stops listening.
    func priceStream(for symbols: [String]) -> AsyncStream<PriceTick>
}
