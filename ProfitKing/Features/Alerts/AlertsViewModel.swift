import Foundation
import Observation

/// State for the Alerts tab: every alert with how close it is to firing.
@Observable
@MainActor
final class AlertsViewModel {
    private(set) var alerts: [PriceAlert] = []
    private(set) var names: [String: String] = [:]
    private(set) var errorMessage: String?
    /// Shows the "which stock?" picker for a new alert.
    var isPickingStock = false
    /// The editor being shown, if any.
    var editor: AlertEditorViewModel?
    let live: LiveQuotes
    /// The "Describe an alert" card.
    let describe: DescribeAlertViewModel

    private let alertStore: any AlertStore
    private let watchlistStore: any WatchlistStore
    private let marketData: any MarketDataService
    private let onOpenStock: (String) -> Void
    private let onAddTicker: () -> Void

    init(
        alertStore: any AlertStore,
        watchlistStore: any WatchlistStore,
        marketData: any MarketDataService,
        interpreter: any AlertInterpreter,
        onOpenStock: @escaping (String) -> Void,
        onAddTicker: @escaping () -> Void
    ) {
        self.alertStore = alertStore
        self.watchlistStore = watchlistStore
        self.marketData = marketData
        self.live = LiveQuotes(marketData: marketData)
        self.onOpenStock = onOpenStock
        self.onAddTicker = onAddTicker
        // The card calls back through this, since `self` isn't usable until init finishes.
        let owner = WeakOwner()
        describe = DescribeAlertViewModel(
            interpreter: interpreter, marketData: marketData, alertStore: alertStore, watchlistStore: watchlistStore,
            onAdded: { owner.viewModel?.refresh() },
            onEdit: { owner.viewModel?.edit($0) }
        )
        owner.viewModel = self
    }

    /// Changes when the card should reload; the view restarts `run()` on change.
    private(set) var refreshID = 0

    /// Reloads from storage and restarts the price stream.
    func refresh() {
        refreshID += 1
    }

    /// Watchlist symbols a new alert can be set on, A–Z.
    var pickableSymbols: [String] { names.keys.sorted() }

    var activeCount: Int { alerts.filter(\.isEnabled).count }
    var pausedCount: Int { alerts.count - activeCount }

    /// "3 active · 1 paused · checked against live prices".
    var summary: String {
        String(localized: "\(activeCount) active · \(pausedCount) paused · checked against live prices")
    }

    func name(for symbol: String) -> String {
        names[symbol] ?? live.quotes[symbol]?.name ?? ""
    }

    /// How close the alert is to firing, from 0 (far) to 1 (met). Paused alerts are 0.
    func proximity(for alert: PriceAlert) -> Double {
        guard alert.isEnabled, let quote = live.quotes[alert.symbol] else { return 0 }
        let distance = alert.distancePercent(price: quote.price, previousClose: quote.previousClose)
        // 10% or more away reads as empty; 0% as full.
        return max(0, 1 - distance / 10)
    }

    /// "Once per day · created Dec 2", plus the end date if there is one.
    func detail(for alert: PriceAlert) -> String {
        let created = alert.createdAt.formatted(.dateTime.month(.abbreviated).day())
        var parts = [alert.repeatRule.shortLabel, String(localized: "created \(created)")]
        if let day = alert.endDayText { parts.append(String(localized: "ends \(day)")) }
        return parts.joined(separator: " · ")
    }

    func distanceText(for alert: PriceAlert) -> String {
        guard alert.isEnabled else { return String(localized: "Paused") }
        if alert.hasEnded(at: .now) { return String(localized: "Ended") }
        guard let quote = live.quotes[alert.symbol] else { return "—" }
        let distance = alert.distancePercent(price: quote.price, previousClose: quote.previousClose)
        return distance == 0 ? String(localized: "Met") : String(localized: "\(PriceFormat.unsignedPercent(distance)) away")
    }

    /// Reloads alerts, then follows their prices until the calling task is cancelled.
    func run() async {
        reload()
        await live.follow(Array(Set(alerts.map(\.symbol))).sorted())
    }

    func reload() {
        alerts = (try? alertStore.alerts()) ?? []
        names = Dictionary(((try? watchlistStore.watchlist()) ?? []).map { ($0.symbol, $0.name) }) { first, _ in first }
        describe.reload()
    }

    func setEnabled(_ enabled: Bool, for alert: PriceAlert) {
        var updated = alert
        updated.isEnabled = enabled
        // Turning an ended alert back on means it should run again.
        if enabled && updated.hasEnded(at: .now) { updated.activeUntil = nil }
        do {
            try alertStore.saveAlert(updated)
            if let index = alerts.firstIndex(where: { $0.id == alert.id }) {
                alerts[index] = updated
            }
        } catch {
            errorMessage = String(localized: "Couldn't update the alert. Try again.")
        }
    }

    func delete(_ alert: PriceAlert) {
        do {
            try alertStore.deleteAlert(id: alert.id)
            alerts.removeAll { $0.id == alert.id }
        } catch {
            errorMessage = String(localized: "Couldn't delete the alert. Try again.")
        }
    }

    func edit(_ alert: PriceAlert) {
        editor = AlertEditorViewModel(
            symbol: alert.symbol,
            name: name(for: alert.symbol),
            currentPrice: live.quotes[alert.symbol]?.price,
            existing: alert,
            alertStore: alertStore
        ) { [weak self] _ in
            self?.editor = nil
            self?.refresh()
        }
    }

    /// Opens an understood alert in the editor, as a new alert.
    private func edit(_ draft: DescribeAlertViewModel.Draft) {
        editor = AlertEditorViewModel(
            symbol: draft.alert.symbol,
            name: draft.name,
            currentPrice: draft.currentPrice,
            template: draft.alert,
            alertStore: alertStore
        ) { [weak self] outcome in
            self?.editor = nil
            if case .saved = outcome { self?.describe.reset() }
            self?.refresh()
        }
    }

    func openStock(_ symbol: String) {
        onOpenStock(symbol)
    }

    /// "+": pick a watchlist stock, or add a ticker first if the watchlist is empty.
    func newAlertTapped() {
        if pickableSymbols.isEmpty {
            onAddTicker()
        } else {
            isPickingStock = true
        }
    }

    func addTapped() {
        onAddTicker()
    }

    /// Opens the editor for a new alert on `symbol`.
    func createAlert(for symbol: String) async {
        var price = live.quotes[symbol]?.price
        if price == nil {
            price = try? await marketData.quotes(for: [symbol]).first?.price
        }
        editor = AlertEditorViewModel(
            symbol: symbol,
            name: name(for: symbol),
            currentPrice: price,
            alertStore: alertStore
        ) { [weak self] _ in
            self?.editor = nil
            self?.refresh()
        }
    }
}

/// Lets the card reach `AlertsViewModel` without keeping it alive.
@MainActor
private final class WeakOwner {
    weak var viewModel: AlertsViewModel?
}
