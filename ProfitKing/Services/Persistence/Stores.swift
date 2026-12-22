import Foundation

/// The stocks the user follows.
@MainActor
protocol WatchlistStore: AnyObject {
    /// All entries, oldest first.
    func watchlist() throws -> [WatchlistEntry]
    func addToWatchlist(_ entry: WatchlistEntry) throws
    func removeFromWatchlist(symbol: String) throws
}

/// The user's price alerts.
@MainActor
protocol AlertStore: AnyObject {
    /// All alerts, newest first.
    func alerts() throws -> [PriceAlert]
    /// Inserts the alert, or replaces the one with the same `id`.
    func saveAlert(_ alert: PriceAlert) throws
    func deleteAlert(id: UUID) throws
}

/// The record of alerts that fired.
@MainActor
protocol ActivityStore: AnyObject {
    /// All events, newest first.
    func events() throws -> [AlertEvent]
    func recordEvent(_ event: AlertEvent) throws
    func markEventRead(id: UUID) throws
    func markAllEventsRead() throws
    /// Deletes events older than `date`.
    func deleteEvents(before date: Date) throws
}

/// Settings and small bits of state kept between launches.
@MainActor
protocol PreferencesStore: AnyObject {
    func preferences() throws -> UserPreferences
    func savePreferences(_ preferences: UserPreferences) throws
}

/// The dashboard's card order.
@MainActor
protocol DashboardLayoutStore: AnyObject {
    /// The saved layout, or nil if the user never changed it.
    func dashboardLayout() throws -> DashboardLayout?
    func saveDashboardLayout(_ layout: DashboardLayout) throws
}

/// Everything the app persists, behind one object.
typealias AppDataStore = WatchlistStore & AlertStore & ActivityStore & PreferencesStore & DashboardLayoutStore
