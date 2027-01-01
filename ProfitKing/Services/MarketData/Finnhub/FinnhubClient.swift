import Foundation

/// Finnhub's REST API: quotes, company names and symbol search.
///
/// The key is sent in the `X-Finnhub-Token` header, not the URL, so it stays out of logs.
/// Company names and 52-week highs change rarely and are cached to save requests
/// (the free plan allows 60 a minute).
actor FinnhubClient {
    private let apiKey: String
    private let http: any HTTPClient
    private let baseURL: URL
    private let now: @Sendable () -> Date

    private var profiles: [String: Profile] = [:]
    private var yearHighs: [String: (value: Double, fetched: Date)] = [:]

    /// Company name and listing exchange.
    struct Profile: Equatable, Sendable {
        let name: String
        let exchange: String
    }

    init(
        apiKey: String,
        http: any HTTPClient = URLSessionHTTPClient(),
        baseURL: URL = URL(string: "https://finnhub.io/api/v1") ?? URL(fileURLWithPath: "/"),
        now: @escaping @Sendable () -> Date = { .now }
    ) {
        self.apiKey = apiKey
        self.http = http
        self.baseURL = baseURL
        self.now = now
    }

    // MARK: Quotes

    /// The quote for `symbol`, or nil if Finnhub doesn't know it.
    func quote(for symbol: String) async throws(MarketDataError) -> Quote? {
        let raw = try await get("quote", ["symbol": symbol], as: RawQuote.self)
        // Finnhub answers unknown symbols with all zeros instead of an error.
        guard raw.c > 0 || raw.pc > 0 else { return nil }
        let profile = try await profile(for: symbol)
        let yearHigh = (try? await fiftyTwoWeekHigh(for: symbol)) ?? nil
        return Quote(
            symbol: symbol,
            name: profile?.name ?? symbol,
            exchange: profile?.exchange ?? "",
            price: raw.c,
            previousClose: raw.pc,
            open: raw.o,
            high: raw.h,
            low: raw.l,
            volume: nil,
            fiftyTwoWeekHigh: max(yearHigh ?? 0, raw.h),
            updatedAt: raw.t > 0 ? Date(timeIntervalSince1970: raw.t) : now()
        )
    }

    /// Name and exchange, fetched once per symbol. Nil for symbols without a profile (some ETFs).
    func profile(for symbol: String) async throws(MarketDataError) -> Profile? {
        if let cached = profiles[symbol] { return cached }
        let raw = try await get("stock/profile2", ["symbol": symbol], as: RawProfile.self)
        guard let name = raw.name, !name.isEmpty else { return nil }
        let profile = Profile(name: name, exchange: Self.shortExchange(raw.exchange ?? ""))
        profiles[symbol] = profile
        return profile
    }

    /// The 52-week high, refreshed at most once a day.
    func fiftyTwoWeekHigh(for symbol: String) async throws(MarketDataError) -> Double? {
        if let cached = yearHighs[symbol], now().timeIntervalSince(cached.fetched) < 86_400 {
            return cached.value
        }
        let raw = try await get("stock/metric", ["symbol": symbol, "metric": "all"], as: RawMetrics.self)
        guard let high = raw.metric?.yearHigh else { return nil }
        yearHighs[symbol] = (high, now())
        return high
    }

    // MARK: Search

    /// US-listed stocks and ETFs matching `query`, best matches first.
    func search(_ query: String) async throws(MarketDataError) -> [SymbolMatch] {
        let raw = try await get("search", ["q": query, "exchange": "US"], as: RawSearch.self)
        let allowedTypes: Set<String> = ["Common Stock", "ETP", "ADR", "REIT"]
        return (raw.result ?? [])
            .filter { !$0.symbol.contains(".") && allowedTypes.contains($0.type ?? "") }
            .prefix(20)
            .map { SymbolMatch(symbol: $0.symbol, name: Self.titleCase($0.description), exchange: "US") }
    }

    // MARK: Earnings

    /// The moment just before the next earnings report in the coming four months, or nil.
    func nextEarnings(for symbol: String) async throws(MarketDataError) -> Date? {
        let calendar = MarketCalendar()
        let today = now()
        let raw = try await get("calendar/earnings", [
            "symbol": symbol,
            "from": calendar.dayText(today),
            "to": calendar.dayText(today.addingTimeInterval(120 * 86_400)),
        ], as: RawEarnings.self)
        return (raw.earningsCalendar ?? [])
            .filter { $0.symbol == symbol }
            .compactMap { report in
                // "amc" means after market close. Other times count from the start of the day.
                calendar.startOfDay(report.date).map { report.hour == "amc" ? calendar.close(on: $0) : $0 }
            }
            .filter { $0 > today }
            .min()
    }

    // MARK: Helpers

    private func get<Response: Decodable>(
        _ path: String,
        _ query: [String: String],
        as type: Response.Type
    ) async throws(MarketDataError) -> Response {
        var components = URLComponents(url: baseURL.appending(path: path), resolvingAgainstBaseURL: false)
        components?.queryItems = query.sorted { $0.key < $1.key }.map { URLQueryItem(name: $0.key, value: $0.value) }
        guard let url = components?.url else { throw .badResponse }
        var request = URLRequest(url: url)
        request.setValue(apiKey, forHTTPHeaderField: "X-Finnhub-Token")
        return try await MarketDataHTTP.get(request, as: type, provider: .finnhub, client: http)
    }

    /// "NASDAQ NMS - GLOBAL MARKET" → "NASDAQ"; "NEW YORK STOCK EXCHANGE, INC." → "NYSE".
    nonisolated static func shortExchange(_ exchange: String) -> String {
        let upper = exchange.uppercased()
        if upper.contains("NASDAQ") { return "NASDAQ" }
        if upper.contains("NEW YORK") { return "NYSE" }
        if upper.contains("ARCA") { return "NYSE Arca" }
        return exchange
    }

    /// "APPLE INC" → "Apple Inc". Finnhub's search returns names in capitals.
    nonisolated static func titleCase(_ name: String) -> String {
        name == name.uppercased() ? name.capitalized : name
    }

    // MARK: Wire formats

    private nonisolated struct RawQuote: Decodable {
        let c: Double
        let h: Double
        let l: Double
        let o: Double
        let pc: Double
        let t: TimeInterval
    }

    private nonisolated struct RawProfile: Decodable {
        let name: String?
        let exchange: String?
    }

    private nonisolated struct RawMetrics: Decodable {
        struct Metric: Decodable {
            let yearHigh: Double?
            enum CodingKeys: String, CodingKey { case yearHigh = "52WeekHigh" }
        }
        let metric: Metric?
    }

    private nonisolated struct RawEarnings: Decodable {
        struct Report: Decodable {
            let symbol: String
            let date: String
            let hour: String?
        }
        let earningsCalendar: [Report]?
    }

    private nonisolated struct RawSearch: Decodable {
        struct Result: Decodable {
            let description: String
            let symbol: String
            let type: String?
        }
        let result: [Result]?
    }
}
