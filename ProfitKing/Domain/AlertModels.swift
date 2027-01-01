import Foundation

/// What makes an alert fire.
nonisolated enum AlertCondition: String, CaseIterable, Codable, Sendable {
    /// Price at or above the target.
    case above
    /// Price at or below the target.
    case below
    /// Price moved at least this many percent, up or down, from the previous close.
    case percentMove
    /// Price rose at least this many percent from the previous close.
    case percentRise
    /// Price fell at least this many percent from the previous close.
    case percentDrop

    /// Whether the alert's value is a percent rather than a price.
    var isPercent: Bool {
        switch self {
        case .above, .below: false
        case .percentMove, .percentRise, .percentDrop: true
        }
    }
}

nonisolated extension AlertCondition {
    /// How many percent of `change` count toward a percent condition: its size for a move
    /// either way, and only the matching direction for a rise or a drop.
    func progress(ofChange change: Double) -> Double {
        switch self {
        case .percentRise: change
        case .percentDrop: -change
        case .above, .below, .percentMove: abs(change)
        }
    }
}

/// How often an alert may fire.
nonisolated enum AlertRepeat: String, CaseIterable, Codable, Sendable {
    /// Fire once, then turn the alert off.
    case once
    /// Fire at most once per trading day.
    case oncePerDay
    /// Fire every time the price crosses into the condition.
    case everyCrossing
}

/// A price alert the user set on one stock.
nonisolated struct PriceAlert: Equatable, Sendable, Identifiable {
    let id: UUID
    var symbol: String
    var condition: AlertCondition
    /// Target price in dollars, or move size in percent for the percent conditions.
    var value: Double
    var repeatRule: AlertRepeat
    var marketHoursOnly: Bool
    var criticalSound: Bool
    var isEnabled: Bool
    let createdAt: Date
    var lastTriggeredAt: Date?
    /// When the alert stops, such as the next earnings report. Nil means it runs until turned off.
    var activeUntil: Date?

    init(
        id: UUID = UUID(),
        symbol: String,
        condition: AlertCondition,
        value: Double,
        repeatRule: AlertRepeat = .oncePerDay,
        marketHoursOnly: Bool = true,
        criticalSound: Bool = false,
        isEnabled: Bool = true,
        createdAt: Date = .now,
        lastTriggeredAt: Date? = nil,
        activeUntil: Date? = nil
    ) {
        self.id = id
        self.symbol = symbol
        self.condition = condition
        self.value = value
        self.repeatRule = repeatRule
        self.marketHoursOnly = marketHoursOnly
        self.criticalSound = criticalSound
        self.isEnabled = isEnabled
        self.createdAt = createdAt
        self.lastTriggeredAt = lastTriggeredAt
        self.activeUntil = activeUntil
    }

    /// Whether `activeUntil` has passed.
    func hasEnded(at date: Date) -> Bool {
        activeUntil.map { date >= $0 } ?? false
    }

    /// How far the price is from triggering, in percent of the current price. Zero once met.
    func distancePercent(price: Double, previousClose: Double) -> Double {
        guard price > 0 else { return 0 }
        switch condition {
        case .above:
            return max(0, (value - price) / price * 100)
        case .below:
            return max(0, (price - value) / price * 100)
        case .percentMove, .percentRise, .percentDrop:
            guard previousClose > 0 else { return 0 }
            let change = (price - previousClose) / previousClose * 100
            return max(0, value - condition.progress(ofChange: change))
        }
    }
}

/// A record of an alert firing, shown in Activity.
nonisolated struct AlertEvent: Equatable, Sendable, Identifiable {
    let id: UUID
    let alertID: UUID?
    let symbol: String
    let condition: AlertCondition
    /// The alert's target price, or its move size in percent.
    let threshold: Double
    let triggerPrice: Double
    /// Previous close, for percent-move alerts.
    let referencePrice: Double?
    let date: Date
    var isRead: Bool

    init(
        id: UUID = UUID(),
        alertID: UUID?,
        symbol: String,
        condition: AlertCondition,
        threshold: Double,
        triggerPrice: Double,
        referencePrice: Double?,
        date: Date,
        isRead: Bool = false
    ) {
        self.id = id
        self.alertID = alertID
        self.symbol = symbol
        self.condition = condition
        self.threshold = threshold
        self.triggerPrice = triggerPrice
        self.referencePrice = referencePrice
        self.date = date
        self.isRead = isRead
    }

    /// Percent moved from `referencePrice`, when known.
    var movePercent: Double? {
        guard let referencePrice, referencePrice > 0 else { return nil }
        return (triggerPrice - referencePrice) / referencePrice * 100
    }
}

/// Settings and small bits of state the user keeps between launches.
nonisolated struct UserPreferences: Equatable, Sendable {
    var quietHoursEnabled = true
    /// Minutes after midnight, local time.
    var quietStartMinutes = 21 * 60
    var quietEndMinutes = 7 * 60
    var muteOnWeekends = true
    var historyRetentionDays = 30
    var hasCompletedOnboarding = false
    /// Most recent first, at most `UserPreferences.maxRecentSearches`.
    var recentSearches: [String] = []

    static let maxRecentSearches = 6
    static let retentionChoices = [7, 30, 90]

    /// Puts `symbol` first in the recent searches, without duplicates.
    mutating func recordSearch(_ symbol: String) {
        recentSearches.removeAll { $0 == symbol }
        recentSearches.insert(symbol, at: 0)
        if recentSearches.count > Self.maxRecentSearches {
            recentSearches.removeLast(recentSearches.count - Self.maxRecentSearches)
        }
    }
}

/// Which dashboard cards show, in order.
nonisolated struct DashboardLayout: Equatable, Sendable {
    var visibleCardIDs: [String]
}
