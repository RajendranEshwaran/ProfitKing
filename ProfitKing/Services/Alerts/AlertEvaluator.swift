import Foundation

/// Decides whether an alert fires and whether its notification is muted. Pure logic, no side effects.
nonisolated struct AlertEvaluator: Sendable {
    private let market: MarketCalendar
    private let localCalendar: Calendar

    /// - Parameters:
    ///   - market: Market hours, for "only during market hours".
    ///   - localCalendar: The user's calendar and time zone, for quiet hours and weekends.
    init(market: MarketCalendar = MarketCalendar(), localCalendar: Calendar = .current) {
        self.market = market
        self.localCalendar = localCalendar
    }

    /// Whether `alert` fires as the price moves from `previousPrice` to `price`.
    /// - Parameters:
    ///   - previousPrice: The last price seen, or nil for the first one.
    ///   - previousClose: Yesterday's close, for percent-move alerts.
    func shouldTrigger(
        _ alert: PriceAlert,
        previousPrice: Double?,
        price: Double,
        previousClose: Double,
        at date: Date
    ) -> Bool {
        guard alert.isEnabled, !alert.hasEnded(at: date) else { return false }
        if alert.marketHoursOnly && !market.isOpen(at: date) { return false }
        if alert.repeatRule == .oncePerDay,
           let last = alert.lastTriggeredAt,
           market.isSameTradingDay(last, date) {
            return false
        }

        guard isMet(alert, price: price, previousClose: previousClose) else { return false }

        switch alert.repeatRule {
        case .once, .oncePerDay:
            return true
        case .everyCrossing:
            // Fire only when the price moves into the condition, not on every tick inside it.
            guard let previousPrice else { return false }
            return !isMet(alert, price: previousPrice, previousClose: previousClose)
        }
    }

    /// The alert as it should be stored after firing at `date`.
    func applyingTrigger(to alert: PriceAlert, at date: Date) -> PriceAlert {
        var fired = alert
        fired.lastTriggeredAt = date
        if alert.repeatRule == .once {
            fired.isEnabled = false
        }
        return fired
    }

    /// Whether notifications are silenced at `date` by quiet hours or weekend muting.
    /// The alert still fires and is recorded in Activity.
    func isMuted(at date: Date, preferences: UserPreferences) -> Bool {
        if preferences.muteOnWeekends && localCalendar.isDateInWeekend(date) {
            return true
        }
        guard preferences.quietHoursEnabled else { return false }
        let parts = localCalendar.dateComponents([.hour, .minute], from: date)
        let minutes = (parts.hour ?? 0) * 60 + (parts.minute ?? 0)
        let start = preferences.quietStartMinutes
        let end = preferences.quietEndMinutes
        if start == end { return false }
        // Quiet hours may wrap past midnight, as 9 PM to 7 AM does.
        return start < end ? (minutes >= start && minutes < end) : (minutes >= start || minutes < end)
    }

    private func isMet(_ alert: PriceAlert, price: Double, previousClose: Double) -> Bool {
        switch alert.condition {
        case .above:
            return price >= alert.value
        case .below:
            return price <= alert.value
        case .percentMove, .percentRise, .percentDrop:
            guard previousClose > 0 else { return false }
            let change = (price - previousClose) / previousClose * 100
            return alert.condition.progress(ofChange: change) >= alert.value
        }
    }
}
