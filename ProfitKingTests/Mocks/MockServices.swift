import Foundation
@testable import ProfitKing

/// A `MarketDataService` with scripted quotes, history and search, and no live ticks.
actor MockMarketDataService: MarketDataService {
    nonisolated let providerName = "Mock data"
    nonisolated let isLive = false
    private let quotesBySymbol: [String: Quote]
    private let historyPoints: [PricePoint]
    private let searchResult: Result<[SymbolMatch], MarketDataError>
    private let earnings: [String: Date]
    private(set) var searchQueries: [String] = []

    init(
        quotes: [Quote] = [],
        history: [PricePoint] = [],
        searchResult: Result<[SymbolMatch], MarketDataError> = .success([]),
        earnings: [String: Date] = [:]
    ) {
        self.earnings = earnings
        self.quotesBySymbol = Dictionary(quotes.map { ($0.symbol, $0) }) { first, _ in first }
        self.historyPoints = history
        self.searchResult = searchResult
    }

    func quotes(for symbols: [String]) async throws(MarketDataError) -> [Quote] {
        symbols.compactMap { quotesBySymbol[$0] }
    }

    func history(for symbol: String, range: ChartRange) async throws(MarketDataError) -> [PricePoint] {
        historyPoints
    }

    func search(_ query: String) async throws(MarketDataError) -> [SymbolMatch] {
        searchQueries.append(query)
        return try searchResult.get()
    }

    func nextEarnings(for symbol: String) async throws(MarketDataError) -> Date? { earnings[symbol] }

    /// Finishes at once, so `follow` and `run` return after loading.
    nonisolated func priceStream(for symbols: [String]) -> AsyncStream<PriceTick> {
        AsyncStream { $0.finish() }
    }
}

/// A `NotificationService` that records deliveries and reports a scripted status.
actor MockNotificationService: NotificationService {
    private var status: NotificationAuthorization
    private let grants: Bool
    private(set) var delivered: [AlertNotification] = []
    private(set) var requestCount = 0

    init(status: NotificationAuthorization = .notDetermined, grants: Bool = true) {
        self.status = status
        self.grants = grants
    }

    func authorizationStatus() async -> NotificationAuthorization { status }

    func requestAuthorization() async -> Bool {
        requestCount += 1
        status = grants ? .authorized : .denied
        return grants
    }

    func deliver(_ notification: AlertNotification) async {
        delivered.append(notification)
    }
}

/// An `AlertInterpreter` with a scripted answer.
struct MockAlertInterpreter: AlertInterpreter {
    var availability: AlertInterpreterAvailability = .available
    var result: Result<AlertInterpretation, AlertInterpreterError> = .failure(.notUnderstood)

    func interpret(_ sentence: String) async throws(AlertInterpreterError) -> AlertInterpretation { try result.get() }
}

/// Builders for test data.
enum Fixtures {
    static func quote(
        _ symbol: String,
        price: Double,
        previousClose: Double,
        name: String? = nil
    ) -> Quote {
        Quote(
            symbol: symbol,
            name: name ?? "\(symbol) Inc",
            exchange: "NASDAQ",
            price: price,
            previousClose: previousClose,
            open: previousClose,
            high: max(price, previousClose),
            low: min(price, previousClose),
            volume: 1_000_000,
            fiftyTwoWeekHigh: max(price, previousClose) * 1.2,
            updatedAt: .now
        )
    }

    static func entry(_ symbol: String, name: String? = nil, addedAt: Date = .now) -> WatchlistEntry {
        WatchlistEntry(symbol: symbol, name: name ?? "\(symbol) Inc", exchange: "NASDAQ", addedAt: addedAt)
    }

    /// A weekday at the given New York time, in a week with no US holiday.
    static func newYork(hour: Int, minute: Int = 0, weekday day: Int = 14) -> Date {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "America/New_York") ?? .gmt
        // October 2026: the 12th is a Monday, the 17th a Saturday.
        return calendar.date(from: DateComponents(year: 2026, month: 10, day: day, hour: hour, minute: minute)) ?? .now
    }
}
