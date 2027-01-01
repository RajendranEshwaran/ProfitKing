import Foundation

/// A stand-in `MarketDataService` with made-up but realistic prices that move every second.
///
/// - Important: Development only. Prices are random walks, not market data.
///   Replace with the Finnhub and Polygon actors once API access is set up.
actor SampleMarketDataService: MarketDataService {
    nonisolated let providerName = String(localized: "Sample data")
    nonisolated let isLive = false

    private nonisolated struct Listing {
        let symbol: String
        let name: String
        let exchange: String
        let previousClose: Double
        let open: Double
        let fiftyTwoWeekHigh: Double
        let volume: Int
    }

    private nonisolated struct LiveState {
        var price: Double
        var high: Double
        var low: Double
        var volume: Int
    }

    private let listings: [String: Listing]
    private var state: [String: LiveState]
    private var lastAdvance = Date.distantPast
    private let tickInterval: Duration
    private let searchDelay: Duration

    /// - Parameters:
    ///   - tickInterval: How often prices move.
    ///   - searchDelay: Simulated network latency for search.
    init(tickInterval: Duration = .seconds(1), searchDelay: Duration = .milliseconds(150)) {
        self.tickInterval = tickInterval
        self.searchDelay = searchDelay
        var listings: [String: Listing] = [:]
        var state: [String: LiveState] = [:]
        for row in Self.catalog {
            let listing = Listing(
                symbol: row.symbol, name: row.name, exchange: row.exchange,
                previousClose: row.previousClose, open: row.open,
                fiftyTwoWeekHigh: row.high52, volume: row.volume
            )
            listings[row.symbol] = listing
            state[row.symbol] = LiveState(
                price: row.price,
                high: max(row.price, row.open),
                low: min(row.price, row.open),
                volume: row.volume
            )
        }
        self.listings = listings
        self.state = state
    }

    func quotes(for symbols: [String]) async throws(MarketDataError) -> [Quote] {
        symbols.compactMap(quote)
    }

    func history(for symbol: String, range: ChartRange) async throws(MarketDataError) -> [PricePoint] {
        guard let live = state[symbol] else { throw .unknownSymbol(symbol) }
        let (count, step) = Self.shape(of: range)
        var generator = SeededGenerator(seed: Self.seed(symbol: symbol, range: range))
        let volatility = Self.volatility(of: range)
        var price = live.price
        var points: [PricePoint] = []
        let end = Date.now
        for index in 0..<count {
            let date = end.addingTimeInterval(-step * Double(index))
            points.append(PricePoint(date: date, price: price))
            price *= 1 + (Double.random(in: -1...1, using: &generator) - 0.08) * volatility
        }
        return points.reversed()
    }

    func search(_ query: String) async throws(MarketDataError) -> [SymbolMatch] {
        let needle = query.trimmingCharacters(in: .whitespaces).uppercased()
        guard !needle.isEmpty else { return [] }
        try? await Task.sleep(for: searchDelay)
        let matches = listings.values.filter {
            $0.symbol.hasPrefix(needle) || $0.name.uppercased().contains(needle)
        }
        return matches
            .sorted { lhs, rhs in
                let lhsPrefix = lhs.symbol.hasPrefix(needle)
                let rhsPrefix = rhs.symbol.hasPrefix(needle)
                return lhsPrefix != rhsPrefix ? lhsPrefix : lhs.symbol < rhs.symbol
            }
            .map { SymbolMatch(symbol: $0.symbol, name: $0.name, exchange: $0.exchange) }
    }

    /// A made-up report four weeks from now, after the close.
    func nextEarnings(for symbol: String) async throws(MarketDataError) -> Date? {
        MarketCalendar().close(on: .now.addingTimeInterval(28 * 86_400))
    }

    nonisolated func priceStream(for symbols: [String]) -> AsyncStream<PriceTick> {
        AsyncStream { continuation in
            let task = Task { [weak self, tickInterval] in
                while !Task.isCancelled {
                    guard let self else { break }
                    for tick in await self.advance(symbols) {
                        continuation.yield(tick)
                    }
                    try? await Task.sleep(for: tickInterval)
                }
                continuation.finish()
            }
            continuation.onTermination = { _ in task.cancel() }
        }
    }

    /// Moves every price one step (at most once per tick interval) and returns ticks for `symbols`.
    private func advance(_ symbols: [String]) -> [PriceTick] {
        let now = Date.now
        if now.timeIntervalSince(lastAdvance) >= tickInterval.seconds * 0.9 {
            lastAdvance = now
            for key in state.keys {
                guard var live = state[key] else { continue }
                live.price = max(0.01, live.price * (1 + Double.random(in: -0.0015...0.0015)))
                live.high = max(live.high, live.price)
                live.low = min(live.low, live.price)
                live.volume += Int.random(in: 0...5_000)
                state[key] = live
            }
        }
        return symbols.compactMap { symbol in
            state[symbol].map { PriceTick(symbol: symbol, price: $0.price, date: now) }
        }
    }

    private func quote(_ symbol: String) -> Quote? {
        guard let listing = listings[symbol], let live = state[symbol] else { return nil }
        return Quote(
            symbol: symbol,
            name: listing.name,
            exchange: listing.exchange,
            price: live.price,
            previousClose: listing.previousClose,
            open: listing.open,
            high: live.high,
            low: live.low,
            volume: live.volume,
            fiftyTwoWeekHigh: max(listing.fiftyTwoWeekHigh, live.high),
            updatedAt: lastAdvance == .distantPast ? .now : lastAdvance
        )
    }

    // MARK: Chart shape

    private nonisolated static func shape(of range: ChartRange) -> (count: Int, step: TimeInterval) {
        switch range {
        case .day: (78, 5 * 60)
        case .week: (35, 3_600 * 3)
        case .month: (22, 86_400)
        case .threeMonths: (63, 86_400)
        case .year: (52, 86_400 * 7)
        }
    }

    private nonisolated static func volatility(of range: ChartRange) -> Double {
        switch range {
        case .day: 0.002
        case .week: 0.006
        case .month: 0.012
        case .threeMonths: 0.015
        case .year: 0.03
        }
    }

    private nonisolated static func seed(symbol: String, range: ChartRange) -> UInt64 {
        (symbol + range.rawValue).unicodeScalars.reduce(UInt64(1469598103934665603)) { hash, scalar in
            (hash ^ UInt64(scalar.value)) &* 1099511628211
        }
    }

    // MARK: Catalog

    private nonisolated struct CatalogRow {
        let symbol: String
        let name: String
        let exchange: String
        let price: Double
        let previousClose: Double
        let open: Double
        let high52: Double
        let volume: Int
    }

    private nonisolated static let catalog: [CatalogRow] = [
        CatalogRow(symbol: "NVDA", name: "NVIDIA Corp", exchange: "NASDAQ", price: 142.18, previousClose: 137.48, open: 138.02, high52: 153.13, volume: 214_600_000),
        CatalogRow(symbol: "AAPL", name: "Apple Inc", exchange: "NASDAQ", price: 231.47, previousClose: 229.02, open: 229.80, high52: 237.23, volume: 48_200_000),
        CatalogRow(symbol: "MSFT", name: "Microsoft Corp", exchange: "NASDAQ", price: 428.90, previousClose: 427.36, open: 427.90, high52: 468.35, volume: 18_900_000),
        CatalogRow(symbol: "AMZN", name: "Amazon.com Inc", exchange: "NASDAQ", price: 201.12, previousClose: 202.21, open: 202.50, high52: 215.90, volume: 37_400_000),
        CatalogRow(symbol: "GOOGL", name: "Alphabet Inc Class A", exchange: "NASDAQ", price: 176.33, previousClose: 178.49, open: 178.10, high52: 191.75, volume: 25_100_000),
        CatalogRow(symbol: "TSLA", name: "Tesla Inc", exchange: "NASDAQ", price: 318.64, previousClose: 328.06, open: 326.40, high52: 358.64, volume: 96_300_000),
        CatalogRow(symbol: "META", name: "Meta Platforms Inc", exchange: "NASDAQ", price: 567.40, previousClose: 560.12, open: 561.00, high52: 602.95, volume: 12_700_000),
        CatalogRow(symbol: "AMD", name: "Advanced Micro Devices", exchange: "NASDAQ", price: 138.55, previousClose: 136.90, open: 137.20, high52: 227.30, volume: 41_800_000),
        CatalogRow(symbol: "PLTR", name: "Palantir Technologies", exchange: "NASDAQ", price: 61.84, previousClose: 60.15, open: 60.40, high52: 66.10, volume: 72_500_000),
        CatalogRow(symbol: "COIN", name: "Coinbase Global Inc", exchange: "NASDAQ", price: 287.12, previousClose: 279.80, open: 281.00, high52: 349.75, volume: 9_800_000),
        CatalogRow(symbol: "SPY", name: "SPDR S&P 500 ETF", exchange: "NYSE", price: 598.21, previousClose: 596.10, open: 596.50, high52: 609.07, volume: 51_300_000),
        CatalogRow(symbol: "NVO", name: "Novo Nordisk A/S ADR", exchange: "NYSE", price: 104.62, previousClose: 105.30, open: 105.10, high52: 148.15, volume: 6_200_000),
        CatalogRow(symbol: "NVS", name: "Novartis AG ADR", exchange: "NYSE", price: 106.47, previousClose: 106.02, open: 106.10, high52: 120.92, volume: 1_900_000),
        CatalogRow(symbol: "NVR", name: "NVR Inc", exchange: "NYSE", price: 8_712.30, previousClose: 8_690.00, open: 8_695.00, high52: 9_964.77, volume: 21_000),
        CatalogRow(symbol: "NVMI", name: "Nova Ltd", exchange: "NASDAQ", price: 196.85, previousClose: 194.40, open: 195.00, high52: 247.21, volume: 310_000),
        CatalogRow(symbol: "NVT", name: "nVent Electric plc", exchange: "NYSE", price: 71.36, previousClose: 72.01, open: 71.90, high52: 86.57, volume: 1_400_000),
        CatalogRow(symbol: "NFLX", name: "Netflix Inc", exchange: "NASDAQ", price: 897.79, previousClose: 889.40, open: 890.10, high52: 941.75, volume: 3_100_000),
        CatalogRow(symbol: "JPM", name: "JPMorgan Chase & Co", exchange: "NYSE", price: 243.88, previousClose: 242.10, open: 242.40, high52: 254.31, volume: 8_600_000),
        CatalogRow(symbol: "V", name: "Visa Inc Class A", exchange: "NYSE", price: 314.02, previousClose: 312.77, open: 313.00, high52: 321.62, volume: 5_400_000),
        CatalogRow(symbol: "DIS", name: "Walt Disney Co", exchange: "NYSE", price: 113.45, previousClose: 114.20, open: 114.00, high52: 123.74, volume: 7_900_000),
    ]
}

/// Deterministic random numbers (SplitMix64), so a chart looks the same each time it loads.
nonisolated struct SeededGenerator: RandomNumberGenerator {
    private var state: UInt64

    init(seed: UInt64) {
        state = seed
    }

    mutating func next() -> UInt64 {
        state &+= 0x9E3779B97F4A7C15
        var value = state
        value = (value ^ (value >> 30)) &* 0xBF58476D1CE4E5B9
        value = (value ^ (value >> 27)) &* 0x94D049BB133111EB
        return value ^ (value >> 31)
    }
}

private extension Duration {
    nonisolated var seconds: Double {
        let parts = components
        return Double(parts.seconds) + Double(parts.attoseconds) / 1e18
    }
}
