import Foundation

/// Watches live prices while the app is open, fires alerts, records them in Activity
/// and posts notifications.
///
/// iOS doesn't keep the app running in the background, so alerts only fire while it is open.
/// Firing them while it's closed needs a server that sends push notifications.
@MainActor
final class AlertMonitor {
    private let marketData: any MarketDataService
    private let alertStore: any AlertStore
    private let activityStore: any ActivityStore
    private let preferencesStore: any PreferencesStore
    private let notifications: any NotificationService
    private let evaluator: AlertEvaluator
    private let now: () -> Date
    private let resubscribeInterval: TimeInterval

    private var task: Task<Void, Never>?
    private var lastPrices: [String: Double] = [:]
    private var previousCloses: [String: Double] = [:]

    /// - Parameters:
    ///   - resubscribeInterval: How often to pick up added or removed alerts, in seconds.
    ///   - now: The clock, replaceable in tests.
    init(
        marketData: any MarketDataService,
        alertStore: any AlertStore,
        activityStore: any ActivityStore,
        preferencesStore: any PreferencesStore,
        notifications: any NotificationService,
        evaluator: AlertEvaluator = AlertEvaluator(),
        resubscribeInterval: TimeInterval = 10,
        now: @escaping () -> Date = { .now }
    ) {
        self.marketData = marketData
        self.alertStore = alertStore
        self.activityStore = activityStore
        self.preferencesStore = preferencesStore
        self.notifications = notifications
        self.evaluator = evaluator
        self.resubscribeInterval = resubscribeInterval
        self.now = now
    }

    /// Starts watching. Calling it again while running does nothing.
    func start() {
        guard task == nil else { return }
        pruneOldEvents()
        task = Task { [weak self] in
            await self?.run()
        }
    }

    func stop() {
        task?.cancel()
        task = nil
    }

    /// Evaluates every enabled alert on `tick.symbol` against the new price.
    func process(_ tick: PriceTick) async {
        let previousPrice = lastPrices[tick.symbol]
        lastPrices[tick.symbol] = tick.price
        guard let alerts = try? alertStore.alerts().filter({ $0.symbol == tick.symbol && $0.isEnabled }),
              !alerts.isEmpty else { return }
        let previousClose = await previousClose(for: tick.symbol)
        let date = now()

        for alert in alerts where evaluator.shouldTrigger(
            alert, previousPrice: previousPrice, price: tick.price, previousClose: previousClose, at: date
        ) {
            await fire(alert, price: tick.price, previousClose: previousClose, at: date)
        }
    }

    private func fire(_ alert: PriceAlert, price: Double, previousClose: Double, at date: Date) async {
        try? alertStore.saveAlert(evaluator.applyingTrigger(to: alert, at: date))
        let event = AlertEvent(
            alertID: alert.id,
            symbol: alert.symbol,
            condition: alert.condition,
            threshold: alert.value,
            triggerPrice: price,
            referencePrice: previousClose,
            date: date
        )
        try? activityStore.recordEvent(event)

        let preferences = (try? preferencesStore.preferences()) ?? UserPreferences()
        guard !evaluator.isMuted(at: date, preferences: preferences) else { return }
        await notifications.deliver(AlertNotification(
            id: event.id.uuidString,
            title: event.title,
            body: String(localized: "\(alert.symbol) is at \(PriceFormat.price(price)) · alert \(alert.condition.summary(value: alert.value))"),
            isTimeSensitive: alert.criticalSound
        ))
    }

    private func run() async {
        while !Task.isCancelled {
            pauseEndedAlerts()
            let symbols = watchedSymbols()
            guard !symbols.isEmpty else {
                try? await Task.sleep(for: .seconds(resubscribeInterval))
                continue
            }
            let deadline = now().addingTimeInterval(resubscribeInterval)
            for await tick in marketData.priceStream(for: symbols) {
                await process(tick)
                if Task.isCancelled || now() >= deadline { break }
            }
        }
    }

    /// Turns off alerts whose end date has passed.
    func pauseEndedAlerts() {
        let date = now()
        for var alert in (try? alertStore.alerts()) ?? [] where alert.isEnabled && alert.hasEnded(at: date) {
            alert.isEnabled = false
            try? alertStore.saveAlert(alert)
        }
    }

    private func watchedSymbols() -> [String] {
        let alerts = (try? alertStore.alerts()) ?? []
        return Array(Set(alerts.filter(\.isEnabled).map(\.symbol))).sorted()
    }

    private func previousClose(for symbol: String) async -> Double {
        if let cached = previousCloses[symbol] { return cached }
        let close = (try? await marketData.quotes(for: [symbol]).first?.previousClose) ?? 0
        previousCloses[symbol] = close
        return close
    }

    private func pruneOldEvents() {
        let days = (try? preferencesStore.preferences().historyRetentionDays) ?? 30
        let cutoff = now().addingTimeInterval(-Double(days) * 86_400)
        try? activityStore.deleteEvents(before: cutoff)
    }
}
