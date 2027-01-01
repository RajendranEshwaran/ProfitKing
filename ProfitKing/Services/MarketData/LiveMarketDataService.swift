import Foundation

/// Real market data, using the API keys in `APIKeyStore`, read on each request:
/// Finnhub for quotes, search and live trades, Polygon for charts.
///
/// Without a Finnhub key it serves `fallback` (sample data), so the app works without any
/// setup and says so through `isLive` and `providerName`. With a Finnhub key but no Polygon
/// key, charts throw `.missingAPIKey(.polygon)` rather than mixing real prices with sample charts.
/// Clients are rebuilt whenever a key changes, so new keys take effect without a restart.
actor LiveMarketDataService: MarketDataService {
    private let keys: any APIKeyStore
    private let fallback: any MarketDataService
    private let http: any HTTPClient
    private let connector: any WebSocketConnecting

    private var finnhub: (key: String, client: FinnhubClient)?
    private var polygon: (key: String, client: PolygonClient)?
    private var hub: (key: String, hub: FinnhubStreamHub)?

    /// Quote requests run at most this many at a time, to stay inside Finnhub's free-plan limits.
    private nonisolated static let maxConcurrentQuotes = 4

    init(
        keys: any APIKeyStore,
        fallback: any MarketDataService,
        http: any HTTPClient = URLSessionHTTPClient(),
        connector: any WebSocketConnecting = URLSessionWebSocketConnector()
    ) {
        self.keys = keys
        self.fallback = fallback
        self.http = http
        self.connector = connector
    }

    nonisolated var isLive: Bool {
        keys.key(for: .finnhub) != nil
    }

    nonisolated var providerName: String {
        guard isLive else { return fallback.providerName }
        return keys.key(for: .polygon) != nil ? "Finnhub · Polygon" : "Finnhub"
    }

    func quotes(for symbols: [String]) async throws(MarketDataError) -> [Quote] {
        guard let client = finnhubClient() else { return try await fallback.quotes(for: symbols) }
        var quotes: [String: Quote] = [:]
        var firstError: MarketDataError?
        for batch in symbols.chunked(into: Self.maxConcurrentQuotes) {
            let results = await withTaskGroup(of: Result<Quote?, MarketDataError>.self) { group in
                for symbol in batch {
                    group.addTask {
                        do throws(MarketDataError) {
                            return .success(try await client.quote(for: symbol))
                        } catch {
                            return .failure(error)
                        }
                    }
                }
                var collected: [Result<Quote?, MarketDataError>] = []
                for await result in group { collected.append(result) }
                return collected
            }
            for result in results {
                switch result {
                case .success(let quote?): quotes[quote.symbol] = quote
                case .success(nil): break
                case .failure(let error): firstError = firstError ?? error
                }
            }
        }
        // Some quotes beat none, but if every request failed the caller should know why.
        if quotes.isEmpty, let firstError { throw firstError }
        return symbols.compactMap { quotes[$0] }
    }

    func history(for symbol: String, range: ChartRange) async throws(MarketDataError) -> [PricePoint] {
        guard isLive else { return try await fallback.history(for: symbol, range: range) }
        guard let client = polygonClient() else { throw .missingAPIKey(.polygon) }
        return try await client.history(for: symbol, range: range)
    }

    func search(_ query: String) async throws(MarketDataError) -> [SymbolMatch] {
        guard let client = finnhubClient() else { return try await fallback.search(query) }
        return try await client.search(query)
    }

    func nextEarnings(for symbol: String) async throws(MarketDataError) -> Date? {
        guard let client = finnhubClient() else { return try await fallback.nextEarnings(for: symbol) }
        return try await client.nextEarnings(for: symbol)
    }

    nonisolated func priceStream(for symbols: [String]) -> AsyncStream<PriceTick> {
        AsyncStream { continuation in
            let task = Task {
                let source = await self.streamSource(for: symbols)
                for await tick in source {
                    continuation.yield(tick)
                }
                continuation.finish()
            }
            continuation.onTermination = { _ in task.cancel() }
        }
    }

    // MARK: Clients

    private func streamSource(for symbols: [String]) -> AsyncStream<PriceTick> {
        guard let key = keys.key(for: .finnhub) else { return fallback.priceStream(for: symbols) }
        if hub?.key != key {
            hub = (key, FinnhubStreamHub(apiKey: key, connector: connector))
        }
        return hub?.hub.stream(for: symbols) ?? fallback.priceStream(for: symbols)
    }

    private func finnhubClient() -> FinnhubClient? {
        guard let key = keys.key(for: .finnhub) else {
            finnhub = nil
            return nil
        }
        if let finnhub, finnhub.key == key { return finnhub.client }
        let client = FinnhubClient(apiKey: key, http: http)
        finnhub = (key, client)
        return client
    }

    private func polygonClient() -> PolygonClient? {
        guard let key = keys.key(for: .polygon) else {
            polygon = nil
            return nil
        }
        if let polygon, polygon.key == key { return polygon.client }
        let client = PolygonClient(apiKey: key, http: http)
        polygon = (key, client)
        return client
    }
}

private extension Array {
    nonisolated func chunked(into size: Int) -> [[Element]] {
        stride(from: 0, to: count, by: size).map { Array(self[$0..<Swift.min($0 + size, count)]) }
    }
}
