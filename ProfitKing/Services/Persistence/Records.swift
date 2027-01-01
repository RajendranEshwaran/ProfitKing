import Foundation
import SwiftData

// SwiftData records. Only `SwiftDataStore` touches these; the rest of the app
// works with the value types in Domain/.

@Model
final class WatchedStockRecord {
    @Attribute(.unique) var symbol: String
    var name: String
    var exchange: String
    var addedAt: Date

    init(symbol: String, name: String, exchange: String, addedAt: Date) {
        self.symbol = symbol
        self.name = name
        self.exchange = exchange
        self.addedAt = addedAt
    }

    var entry: WatchlistEntry {
        WatchlistEntry(symbol: symbol, name: name, exchange: exchange, addedAt: addedAt)
    }
}

@Model
final class PriceAlertRecord {
    @Attribute(.unique) var id: UUID
    var symbol: String
    var conditionRaw: String
    var value: Double
    var repeatRaw: String
    var marketHoursOnly: Bool
    var criticalSound: Bool
    var isEnabled: Bool
    var createdAt: Date
    var lastTriggeredAt: Date?
    var activeUntil: Date?

    init(_ alert: PriceAlert) {
        id = alert.id
        symbol = alert.symbol
        conditionRaw = alert.condition.rawValue
        value = alert.value
        repeatRaw = alert.repeatRule.rawValue
        marketHoursOnly = alert.marketHoursOnly
        criticalSound = alert.criticalSound
        isEnabled = alert.isEnabled
        createdAt = alert.createdAt
        lastTriggeredAt = alert.lastTriggeredAt
        activeUntil = alert.activeUntil
    }

    func update(from alert: PriceAlert) {
        symbol = alert.symbol
        conditionRaw = alert.condition.rawValue
        value = alert.value
        repeatRaw = alert.repeatRule.rawValue
        marketHoursOnly = alert.marketHoursOnly
        criticalSound = alert.criticalSound
        isEnabled = alert.isEnabled
        lastTriggeredAt = alert.lastTriggeredAt
        activeUntil = alert.activeUntil
    }

    var alert: PriceAlert {
        PriceAlert(
            id: id,
            symbol: symbol,
            condition: AlertCondition(rawValue: conditionRaw) ?? .above,
            value: value,
            repeatRule: AlertRepeat(rawValue: repeatRaw) ?? .oncePerDay,
            marketHoursOnly: marketHoursOnly,
            criticalSound: criticalSound,
            isEnabled: isEnabled,
            createdAt: createdAt,
            lastTriggeredAt: lastTriggeredAt,
            activeUntil: activeUntil
        )
    }
}

@Model
final class AlertEventRecord {
    @Attribute(.unique) var id: UUID
    var alertID: UUID?
    var symbol: String
    var conditionRaw: String
    var threshold: Double
    var triggerPrice: Double
    var referencePrice: Double?
    var date: Date
    var isRead: Bool

    init(_ event: AlertEvent) {
        id = event.id
        alertID = event.alertID
        symbol = event.symbol
        conditionRaw = event.condition.rawValue
        threshold = event.threshold
        triggerPrice = event.triggerPrice
        referencePrice = event.referencePrice
        date = event.date
        isRead = event.isRead
    }

    var event: AlertEvent {
        AlertEvent(
            id: id,
            alertID: alertID,
            symbol: symbol,
            condition: AlertCondition(rawValue: conditionRaw) ?? .above,
            threshold: threshold,
            triggerPrice: triggerPrice,
            referencePrice: referencePrice,
            date: date,
            isRead: isRead
        )
    }
}

/// A single row holding preferences and the dashboard layout.
@Model
final class PreferencesRecord {
    var quietHoursEnabled: Bool
    var quietStartMinutes: Int
    var quietEndMinutes: Int
    var muteOnWeekends: Bool
    var historyRetentionDays: Int
    var hasCompletedOnboarding: Bool
    var recentSearches: [String]
    /// Empty until the user changes the dashboard.
    var dashboardCardIDs: [String]
    var hasCustomDashboard: Bool

    init(_ preferences: UserPreferences = UserPreferences()) {
        quietHoursEnabled = preferences.quietHoursEnabled
        quietStartMinutes = preferences.quietStartMinutes
        quietEndMinutes = preferences.quietEndMinutes
        muteOnWeekends = preferences.muteOnWeekends
        historyRetentionDays = preferences.historyRetentionDays
        hasCompletedOnboarding = preferences.hasCompletedOnboarding
        recentSearches = preferences.recentSearches
        dashboardCardIDs = []
        hasCustomDashboard = false
    }

    func update(from preferences: UserPreferences) {
        quietHoursEnabled = preferences.quietHoursEnabled
        quietStartMinutes = preferences.quietStartMinutes
        quietEndMinutes = preferences.quietEndMinutes
        muteOnWeekends = preferences.muteOnWeekends
        historyRetentionDays = preferences.historyRetentionDays
        hasCompletedOnboarding = preferences.hasCompletedOnboarding
        recentSearches = preferences.recentSearches
    }

    var preferences: UserPreferences {
        UserPreferences(
            quietHoursEnabled: quietHoursEnabled,
            quietStartMinutes: quietStartMinutes,
            quietEndMinutes: quietEndMinutes,
            muteOnWeekends: muteOnWeekends,
            historyRetentionDays: historyRetentionDays,
            hasCompletedOnboarding: hasCompletedOnboarding,
            recentSearches: recentSearches
        )
    }
}

/// Every SwiftData model the app stores. The `ModelContainer` is built from this list.
enum AppSchema {
    static let models: [any PersistentModel.Type] = [
        WatchedStockRecord.self,
        PriceAlertRecord.self,
        AlertEventRecord.self,
        PreferencesRecord.self,
    ]
}
