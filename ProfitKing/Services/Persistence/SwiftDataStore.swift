import Foundation
import SwiftData

/// Persists the app's data with SwiftData. Implements every store protocol.
@MainActor
final class SwiftDataStore: AppDataStore {
    private let context: ModelContext
    /// Kept so the container outlives this store: a `ModelContext` doesn't retain it,
    /// and fetching after the container is gone crashes.
    private let container: ModelContainer

    /// - Parameter container: The app's container. The store uses its `mainContext`.
    init(container: ModelContainer) {
        self.container = container
        self.context = container.mainContext
    }

    /// A store backed by a fresh in-memory container, for Previews and tests.
    static func inMemory() throws -> SwiftDataStore {
        let schema = Schema(AppSchema.models)
        let container = try ModelContainer(
            for: schema,
            configurations: ModelConfiguration(schema: schema, isStoredInMemoryOnly: true)
        )
        return SwiftDataStore(container: container)
    }

    // MARK: WatchlistStore

    func watchlist() throws -> [WatchlistEntry] {
        let descriptor = FetchDescriptor<WatchedStockRecord>(sortBy: [SortDescriptor(\.addedAt)])
        return try context.fetch(descriptor).map(\.entry)
    }

    func addToWatchlist(_ entry: WatchlistEntry) throws {
        guard try watchedRecord(symbol: entry.symbol) == nil else { return }
        context.insert(WatchedStockRecord(
            symbol: entry.symbol,
            name: entry.name,
            exchange: entry.exchange,
            addedAt: entry.addedAt
        ))
        try context.save()
    }

    func removeFromWatchlist(symbol: String) throws {
        if let record = try watchedRecord(symbol: symbol) {
            context.delete(record)
            try context.save()
        }
    }

    private func watchedRecord(symbol: String) throws -> WatchedStockRecord? {
        var descriptor = FetchDescriptor<WatchedStockRecord>(predicate: #Predicate { $0.symbol == symbol })
        descriptor.fetchLimit = 1
        return try context.fetch(descriptor).first
    }

    // MARK: AlertStore

    func alerts() throws -> [PriceAlert] {
        let descriptor = FetchDescriptor<PriceAlertRecord>(sortBy: [SortDescriptor(\.createdAt, order: .reverse)])
        return try context.fetch(descriptor).map(\.alert)
    }

    func saveAlert(_ alert: PriceAlert) throws {
        if let record = try alertRecord(id: alert.id) {
            record.update(from: alert)
        } else {
            context.insert(PriceAlertRecord(alert))
        }
        try context.save()
    }

    func deleteAlert(id: UUID) throws {
        if let record = try alertRecord(id: id) {
            context.delete(record)
            try context.save()
        }
    }

    private func alertRecord(id: UUID) throws -> PriceAlertRecord? {
        var descriptor = FetchDescriptor<PriceAlertRecord>(predicate: #Predicate { $0.id == id })
        descriptor.fetchLimit = 1
        return try context.fetch(descriptor).first
    }

    // MARK: ActivityStore

    func events() throws -> [AlertEvent] {
        let descriptor = FetchDescriptor<AlertEventRecord>(sortBy: [SortDescriptor(\.date, order: .reverse)])
        return try context.fetch(descriptor).map(\.event)
    }

    func recordEvent(_ event: AlertEvent) throws {
        context.insert(AlertEventRecord(event))
        try context.save()
    }

    func markEventRead(id: UUID) throws {
        var descriptor = FetchDescriptor<AlertEventRecord>(predicate: #Predicate { $0.id == id })
        descriptor.fetchLimit = 1
        if let record = try context.fetch(descriptor).first, !record.isRead {
            record.isRead = true
            try context.save()
        }
    }

    func markAllEventsRead() throws {
        let unread = try context.fetch(FetchDescriptor<AlertEventRecord>(predicate: #Predicate { !$0.isRead }))
        guard !unread.isEmpty else { return }
        unread.forEach { $0.isRead = true }
        try context.save()
    }

    func deleteEvents(before date: Date) throws {
        try context.delete(model: AlertEventRecord.self, where: #Predicate { $0.date < date })
        try context.save()
    }

    // MARK: PreferencesStore

    func preferences() throws -> UserPreferences {
        try preferencesRecord().preferences
    }

    func savePreferences(_ preferences: UserPreferences) throws {
        try preferencesRecord().update(from: preferences)
        try context.save()
    }

    // MARK: DashboardLayoutStore

    func dashboardLayout() throws -> DashboardLayout? {
        let record = try preferencesRecord()
        return record.hasCustomDashboard ? DashboardLayout(visibleCardIDs: record.dashboardCardIDs) : nil
    }

    func saveDashboardLayout(_ layout: DashboardLayout) throws {
        let record = try preferencesRecord()
        record.dashboardCardIDs = layout.visibleCardIDs
        record.hasCustomDashboard = true
        try context.save()
    }

    /// The single preferences row, created on first use.
    private func preferencesRecord() throws -> PreferencesRecord {
        var descriptor = FetchDescriptor<PreferencesRecord>()
        descriptor.fetchLimit = 1
        if let record = try context.fetch(descriptor).first {
            return record
        }
        let record = PreferencesRecord()
        context.insert(record)
        try context.save()
        return record
    }
}
