import Foundation
import Observation

/// State for Stock detail: live quote, chart, stats, and this stock's alerts.
@Observable
@MainActor
final class StockDetailViewModel {
    let symbol: String
    private(set) var quote: Quote?
    private(set) var history: [PricePoint] = []
    private(set) var alerts: [PriceAlert] = []
    private(set) var isWatched = false
    private(set) var isLoadingChart = false
    private(set) var errorMessage: String?
    var range: ChartRange = .day {
        didSet {
            if range != oldValue { Task { await loadHistory() } }
        }
    }
    /// The editor being shown, if any.
    var editor: AlertEditorViewModel?

    let providerName: String

    private let marketData: any MarketDataService
    private let watchlistStore: any WatchlistStore
    private let alertStore: any AlertStore
    private let onShowAllAlerts: () -> Void

    init(
        symbol: String,
        marketData: any MarketDataService,
        watchlistStore: any WatchlistStore,
        alertStore: any AlertStore,
        onShowAllAlerts: @escaping () -> Void
    ) {
        self.symbol = symbol
        self.marketData = marketData
        self.watchlistStore = watchlistStore
        self.alertStore = alertStore
        self.onShowAllAlerts = onShowAllAlerts
        self.providerName = marketData.providerName
    }

    /// The alert drawn on the chart: the first enabled price alert.
    var chartAlert: PriceAlert? {
        alerts.first { $0.isEnabled && $0.condition != .percentMove }
    }

    var chartAlertLabel: String? {
        guard let alert = chartAlert else { return nil }
        let sign = alert.condition == .above ? "≥" : "≤"
        return String(localized: "Alert \(sign) \(PriceFormat.price(alert.value))")
    }

    var headline: String {
        quote.map { "\($0.symbol) · \($0.exchange)" } ?? symbol
    }

    var priceText: String {
        quote.map { PriceFormat.price($0.price) } ?? "—"
    }

    /// "▲ +4.70 (3.42%)".
    var changeText: String? {
        guard let quote else { return nil }
        let arrow = quote.isUp ? "▲" : "▼"
        return "\(arrow) \(PriceFormat.change(quote.change)) (\(PriceFormat.unsignedPercent(abs(quote.changePercent), fractionDigits: 2)))"
    }

    /// Open, High, Low, Prev close, Volume, 52w high.
    var stats: [(label: String, value: String)] {
        guard let quote else { return [] }
        return [
            (String(localized: "Open"), PriceFormat.price(quote.open)),
            (String(localized: "High"), PriceFormat.price(quote.high)),
            (String(localized: "Low"), PriceFormat.price(quote.low)),
            (String(localized: "Prev close"), PriceFormat.price(quote.previousClose)),
            (String(localized: "Volume"), PriceFormat.volume(quote.volume)),
            (String(localized: "52w high"), PriceFormat.price(quote.fiftyTwoWeekHigh)),
        ]
    }

    func distanceText(for alert: PriceAlert) -> String {
        guard alert.isEnabled else { return String(localized: "Paused") }
        guard let quote else { return "" }
        let distance = alert.distancePercent(price: quote.price, previousClose: quote.previousClose)
        return distance == 0 ? String(localized: "Met") : String(localized: "\(PriceFormat.unsignedPercent(distance)) away")
    }

    /// Loads everything, then follows the live price until the calling task is cancelled.
    func run() async {
        reloadLocal()
        do {
            quote = try await marketData.quotes(for: [symbol]).first
        } catch {
            errorMessage = String(localized: "Couldn't load \(symbol). Check your connection.")
        }
        await loadHistory()
        for await tick in marketData.priceStream(for: [symbol]) {
            guard let current = quote else { continue }
            quote = current.updating(price: tick.price, at: tick.date)
            if range == .day {
                history.append(PricePoint(date: tick.date, price: tick.price))
            }
        }
    }

    func toggleWatchlist() {
        do {
            if isWatched {
                try watchlistStore.removeFromWatchlist(symbol: symbol)
            } else {
                try watchlistStore.addToWatchlist(WatchlistEntry(
                    symbol: symbol, name: quote?.name ?? symbol, exchange: quote?.exchange ?? "", addedAt: .now
                ))
            }
            isWatched.toggle()
        } catch {
            errorMessage = String(localized: "Couldn't update your watchlist. Try again.")
        }
    }

    func createAlert() {
        editor = makeEditor(existing: nil)
    }

    func edit(_ alert: PriceAlert) {
        editor = makeEditor(existing: alert)
    }

    func showAllAlerts() {
        onShowAllAlerts()
    }

    private func makeEditor(existing: PriceAlert?) -> AlertEditorViewModel {
        AlertEditorViewModel(
            symbol: symbol,
            name: quote?.name ?? symbol,
            currentPrice: quote?.price,
            existing: existing,
            alertStore: alertStore
        ) { [weak self] _ in
            self?.editor = nil
            self?.reloadLocal()
        }
    }

    private func reloadLocal() {
        isWatched = ((try? watchlistStore.watchlist()) ?? []).contains { $0.symbol == symbol }
        alerts = ((try? alertStore.alerts()) ?? []).filter { $0.symbol == symbol }
    }

    private func loadHistory() async {
        isLoadingChart = true
        let requested = range
        let points = (try? await marketData.history(for: symbol, range: requested)) ?? []
        guard requested == range else { return }
        history = points
        isLoadingChart = false
    }
}
