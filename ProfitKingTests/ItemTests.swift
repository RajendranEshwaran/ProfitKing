import Foundation
import SwiftData
import Testing
@testable import ProfitKing

/// Each test gets a fresh in-memory store, so tests never touch the app's persistent data.
@MainActor
struct ItemTests {
    let container: ModelContainer
    let context: ModelContext

    init() throws {
        container = try ModelContainer(
            for: Item.self,
            configurations: ModelConfiguration(isStoredInMemoryOnly: true)
        )
        context = container.mainContext
    }

    @Test func insertPersistsTimestamp() throws {
        let date = Date(timeIntervalSince1970: 1_000_000)
        context.insert(Item(timestamp: date))
        try context.save()

        let items = try context.fetch(FetchDescriptor<Item>())
        #expect(items.count == 1)
        #expect(items.first?.timestamp == date)
    }

    @Test func deleteRemovesItem() throws {
        let item = Item(timestamp: .now)
        context.insert(item)
        try context.save()

        context.delete(item)
        try context.save()

        #expect(try context.fetchCount(FetchDescriptor<Item>()) == 0)
    }

    @Test func fetchSortsByTimestamp() throws {
        let dates = [3, 1, 2].map { Date(timeIntervalSince1970: TimeInterval($0)) }
        dates.forEach { context.insert(Item(timestamp: $0)) }
        try context.save()

        let sorted = try context.fetch(FetchDescriptor<Item>(sortBy: [SortDescriptor(\.timestamp)]))
        #expect(sorted.map(\.timestamp) == dates.sorted())
    }
}
