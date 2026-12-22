import Foundation
import SwiftUI
import Testing
@testable import ProfitKing

@MainActor
struct SwiftDataStoreTests {
    @Test func watchlistAddsOnceAndRemoves() throws {
        let store = try SwiftDataStore.inMemory()
        try store.addToWatchlist(Fixtures.entry("NVDA", addedAt: .now.addingTimeInterval(-10)))
        try store.addToWatchlist(Fixtures.entry("AAPL"))
        try store.addToWatchlist(Fixtures.entry("NVDA"))

        #expect(try store.watchlist().map(\.symbol) == ["NVDA", "AAPL"])

        try store.removeFromWatchlist(symbol: "NVDA")
        #expect(try store.watchlist().map(\.symbol) == ["AAPL"])
    }

    @Test func alertsSaveUpdateAndDelete() throws {
        let store = try SwiftDataStore.inMemory()
        var alert = PriceAlert(symbol: "NVDA", condition: .above, value: 145)
        try store.saveAlert(alert)
        alert.value = 150
        alert.isEnabled = false
        try store.saveAlert(alert)

        let saved = try store.alerts()
        #expect(saved.count == 1)
        #expect(saved.first?.value == 150)
        #expect(saved.first?.isEnabled == false)

        try store.deleteAlert(id: alert.id)
        #expect(try store.alerts().isEmpty)
    }

    @Test func eventsMarkReadAndPrune() throws {
        let store = try SwiftDataStore.inMemory()
        let old = AlertEvent(alertID: nil, symbol: "A", condition: .above, threshold: 1, triggerPrice: 1,
                             referencePrice: nil, date: .now.addingTimeInterval(-86_400 * 40))
        let recent = AlertEvent(alertID: nil, symbol: "B", condition: .below, threshold: 1, triggerPrice: 1,
                                referencePrice: nil, date: .now)
        try store.recordEvent(old)
        try store.recordEvent(recent)

        try store.markEventRead(id: recent.id)
        #expect(try store.events().first { $0.id == recent.id }?.isRead == true)

        try store.markAllEventsRead()
        #expect(try store.events().allSatisfy(\.isRead))

        try store.deleteEvents(before: .now.addingTimeInterval(-86_400 * 30))
        #expect(try store.events().map(\.symbol) == ["B"])
    }

    @Test func preferencesAndLayoutPersist() throws {
        let store = try SwiftDataStore.inMemory()
        #expect(try store.dashboardLayout() == nil)

        var preferences = try store.preferences()
        preferences.muteOnWeekends = false
        preferences.historyRetentionDays = 90
        try store.savePreferences(preferences)
        try store.saveDashboardLayout(DashboardLayout(visibleCardIDs: ["myStocks"]))

        #expect(try store.preferences() == preferences)
        #expect(try store.dashboardLayout() == DashboardLayout(visibleCardIDs: ["myStocks"]))
    }
}

@MainActor
struct AlertMonitorTests {
    private func makeSUT(
        mutedPreferences: Bool = false
    ) throws -> (AlertMonitor, SwiftDataStore, MockNotificationService) {
        let store = try SwiftDataStore.inMemory()
        var preferences = try store.preferences()
        preferences.quietHoursEnabled = mutedPreferences
        preferences.quietStartMinutes = 0
        preferences.quietEndMinutes = 24 * 60 - 1
        preferences.muteOnWeekends = false
        try store.savePreferences(preferences)
        let notifications = MockNotificationService(status: .authorized)
        let market = MockMarketDataService(quotes: [Fixtures.quote("NVDA", price: 140, previousClose: 137)])
        let monitor = AlertMonitor(
            marketData: market, alertStore: store, activityStore: store, preferencesStore: store,
            notifications: notifications, now: { Fixtures.newYork(hour: 12) }
        )
        return (monitor, store, notifications)
    }

    @Test func firingRecordsActivityNotifiesAndStampsTheAlert() async throws {
        let (monitor, store, notifications) = try makeSUT()
        let alert = PriceAlert(symbol: "NVDA", condition: .above, value: 145, repeatRule: .once)
        try store.saveAlert(alert)

        await monitor.process(PriceTick(symbol: "NVDA", price: 144, date: .now))
        #expect(try store.events().isEmpty)

        await monitor.process(PriceTick(symbol: "NVDA", price: 145.5, date: .now))

        let events = try store.events()
        #expect(events.count == 1)
        #expect(events.first?.triggerPrice == 145.5)
        #expect(await notifications.delivered.count == 1)
        let stored = try store.alerts().first
        #expect(stored?.isEnabled == false)
        #expect(stored?.lastTriggeredAt != nil)
    }

    @Test func mutedAlertsAreRecordedWithoutANotification() async throws {
        let (monitor, store, notifications) = try makeSUT(mutedPreferences: true)
        try store.saveAlert(PriceAlert(symbol: "NVDA", condition: .above, value: 145))

        await monitor.process(PriceTick(symbol: "NVDA", price: 146, date: .now))

        #expect(try store.events().count == 1)
        #expect(await notifications.delivered.isEmpty)
    }

    @Test func otherSymbolsAreIgnored() async throws {
        let (monitor, store, _) = try makeSUT()
        try store.saveAlert(PriceAlert(symbol: "NVDA", condition: .above, value: 1))

        await monitor.process(PriceTick(symbol: "AAPL", price: 500, date: .now))

        #expect(try store.events().isEmpty)
    }
}

@MainActor
struct CardRegistryTests {
    private struct StubCard: DashboardCard {
        final class Model {}
        let id: DashboardCardID
        let title = "Stub"
        let systemImage = "square"
        let viewModel = Model()
        func makeView() -> some View { EmptyView() }
    }

    private let a = DashboardCardID(rawValue: "a")
    private let b = DashboardCardID(rawValue: "b")
    private let c = DashboardCardID(rawValue: "c")

    private func registerAll(_ registry: CardRegistry) {
        for id in [a, b, c] { registry.register(StubCard(id: id)) }
    }

    @Test func showsCardsInRegistrationOrderByDefault() throws {
        let registry = CardRegistry(layoutStore: try SwiftDataStore.inMemory())
        registerAll(registry)
        #expect(registry.visibleIDs == [a, b, c])
        #expect(registry.hiddenCards.isEmpty)
    }

    @Test func hideShowAndMoveAreSavedAndRestored() throws {
        let store = try SwiftDataStore.inMemory()
        let registry = CardRegistry(layoutStore: store)
        registerAll(registry)

        registry.move(fromOffsets: IndexSet(integer: 2), toOffset: 0)
        registry.hide(b)
        #expect(registry.visibleIDs == [c, a])
        #expect(registry.hiddenCards.map(\.id) == [b])

        let relaunched = CardRegistry(layoutStore: store)
        registerAll(relaunched)
        #expect(relaunched.visibleIDs == [c, a])

        relaunched.show(b)
        #expect(relaunched.visibleIDs == [c, a, b])
    }

    @Test func registeringTwiceDoesNotDuplicate() throws {
        let registry = CardRegistry(layoutStore: try SwiftDataStore.inMemory())
        registry.register(StubCard(id: a))
        registry.register(StubCard(id: a))
        #expect(registry.visibleIDs == [a])
    }
}

@MainActor
struct NavigationRouterTests {
    @Test func stackPushesWithoutDuplicates() {
        let router = NavigationRouter()
        router.show(.stock(symbol: "NVDA"))
        router.show(.stock(symbol: "NVDA"))
        #expect(router.path == [.stock(symbol: "NVDA")])
        router.popToRoot()
        #expect(router.path.isEmpty)
    }

    @Test func splitViewUsesTheDetailColumnAndCarriesStateAcross() {
        let router = NavigationRouter()
        router.show(.stock(symbol: "NVDA"))
        router.setUsesSplitView(true)
        #expect(router.detail == .stock(symbol: "NVDA"))
        #expect(router.path.isEmpty)

        router.show(.stock(symbol: "AAPL"))
        #expect(router.detail == .stock(symbol: "AAPL"))

        router.setUsesSplitView(false)
        #expect(router.path == [.stock(symbol: "AAPL")])
    }
}
