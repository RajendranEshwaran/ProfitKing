import Foundation

/// Polygon's REST API, used for chart history (aggregate bars).
///
/// The key goes in an `Authorization: Bearer` header, not the URL. The free plan allows
/// 5 requests a minute and serves data up to the previous session, so results are cached
/// and the 1D chart shows the most recent session Polygon has, which may be yesterday's.
actor PolygonClient {
    private let apiKey: String
    private let http: any HTTPClient
    private let baseURL: URL
    private let now: @Sendable () -> Date
    private var cache: [CacheKey: (points: [PricePoint], fetched: Date)] = [:]

    private struct CacheKey: Hashable {
        let symbol: String
        let range: ChartRange
    }

    init(
        apiKey: String,
        http: any HTTPClient = URLSessionHTTPClient(),
        baseURL: URL = URL(string: "https://api.polygon.io") ?? URL(fileURLWithPath: "/"),
        now: @escaping @Sendable () -> Date = { .now }
    ) {
        self.apiKey = apiKey
        self.http = http
        self.baseURL = baseURL
        self.now = now
    }

    /// Price history for `range`, oldest first.
    func history(for symbol: String, range: ChartRange) async throws(MarketDataError) -> [PricePoint] {
        let key = CacheKey(symbol: symbol, range: range)
        if let cached = cache[key], now().timeIntervalSince(cached.fetched) < Self.cacheLifetime(for: range) {
            return cached.points
        }
        let plan = Self.plan(for: range, now: now())
        let path = "v2/aggs/ticker/\(symbol)/range/\(plan.multiplier)/\(plan.timespan)/\(plan.from)/\(plan.to)"
        let raw = try await get(path, ["adjusted": "true", "sort": "asc", "limit": "50000"])
        var points = (raw.results ?? []).map {
            PricePoint(date: Date(timeIntervalSince1970: $0.t / 1000), price: $0.c)
        }
        if range == .day {
            points = Self.lastSession(of: points)
        }
        cache[key] = (points, now())
        return points
    }

    /// Checks the key with one cheap request. Throws `.invalidAPIKey` if Polygon rejects it.
    func validateKey() async throws(MarketDataError) {
        _ = try await get("v2/aggs/ticker/AAPL/prev", [:])
    }

    // MARK: Helpers

    private func get(_ path: String, _ query: [String: String]) async throws(MarketDataError) -> RawAggregates {
        var components = URLComponents(url: baseURL.appending(path: path), resolvingAgainstBaseURL: false)
        if !query.isEmpty {
            components?.queryItems = query.sorted { $0.key < $1.key }.map { URLQueryItem(name: $0.key, value: $0.value) }
        }
        guard let url = components?.url else { throw .badResponse }
        var request = URLRequest(url: url)
        request.setValue("Bearer \(apiKey)", forHTTPHeaderField: "Authorization")
        return try await MarketDataHTTP.get(request, as: RawAggregates.self, provider: .polygon, client: http)
    }

    /// Bar size and date window for a chart range.
    nonisolated static func plan(for range: ChartRange, now: Date) -> (multiplier: Int, timespan: String, from: String, to: String) {
        let calendar = newYorkCalendar
        func daysAgo(_ days: Int) -> Date { calendar.date(byAdding: .day, value: -days, to: now) ?? now }
        let to = dayString(now)
        switch range {
        // A few days back, so a weekend or holiday still leaves a session to show.
        case .day: return (5, "minute", dayString(daysAgo(5)), to)
        case .week: return (30, "minute", dayString(daysAgo(7)), to)
        case .month: return (1, "day", dayString(daysAgo(31)), to)
        case .threeMonths: return (1, "day", dayString(daysAgo(92)), to)
        case .year: return (1, "day", dayString(daysAgo(366)), to)
        }
    }

    /// The bars from the latest New York trading day in `points`.
    nonisolated static func lastSession(of points: [PricePoint]) -> [PricePoint] {
        guard let last = points.last else { return [] }
        let calendar = newYorkCalendar
        return points.filter { calendar.isDate($0.date, inSameDayAs: last.date) }
    }

    nonisolated static func cacheLifetime(for range: ChartRange) -> TimeInterval {
        switch range {
        case .day, .week: 5 * 60
        case .month, .threeMonths, .year: 60 * 60
        }
    }

    private nonisolated static var newYorkCalendar: Calendar {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "America/New_York") ?? .gmt
        return calendar
    }

    private nonisolated static func dayString(_ date: Date) -> String {
        let parts = newYorkCalendar.dateComponents([.year, .month, .day], from: date)
        return String(format: "%04d-%02d-%02d", parts.year ?? 1970, parts.month ?? 1, parts.day ?? 1)
    }

    private nonisolated struct RawAggregates: Decodable {
        struct Bar: Decodable {
            let t: TimeInterval
            let c: Double
        }
        let results: [Bar]?
    }
}
