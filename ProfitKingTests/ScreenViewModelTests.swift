import Foundation
import Testing
@testable import ProfitKing

@MainActor
struct SignupViewModelTests {
    private let session = UserSession(userID: "u1", email: "ada@example.com")

    private func makeSUT(
        result: Result<UserSession, AuthError>? = nil
    ) -> (SignupViewModel, MockAuthService, EventRecorder<SignupEvent>) {
        let service = MockAuthService(result: result ?? .success(session))
        let recorder = EventRecorder<SignupEvent>()
        let viewModel = SignupViewModel(authService: service) { recorder.record($0) }
        return (viewModel, service, recorder)
    }

    private func fill(_ viewModel: SignupViewModel) {
        viewModel.name = " Ada "
        viewModel.email = " ada@example.com "
        viewModel.password = "Abcdefg1!"
    }

    @Test func termsStartUncheckedAndAreRequired() {
        let (viewModel, _, _) = makeSUT()
        fill(viewModel)
        #expect(!viewModel.agreedToTerms)
        #expect(!viewModel.canSubmit)
        #expect(viewModel.submitHint != nil)

        viewModel.agreedToTerms = true
        #expect(viewModel.canSubmit)
        #expect(viewModel.submitHint == nil)
    }

    @Test func weakPasswordBlocksSubmit() {
        let (viewModel, _, _) = makeSUT()
        fill(viewModel)
        viewModel.agreedToTerms = true
        viewModel.password = "short"
        #expect(!viewModel.canSubmit)
    }

    @Test func createAccountSendsTrimmedDetailsAndReportsSignedUp() async {
        let (viewModel, service, recorder) = makeSUT()
        fill(viewModel)
        viewModel.agreedToTerms = true

        await viewModel.createAccount()

        #expect(await service.receivedRegistrations == [.init(name: "Ada", email: "ada@example.com", password: "Abcdefg1!")])
        #expect(recorder.events == [.signedUp(session)])
    }

    @Test func emailInUseShowsAMessage() async {
        let (viewModel, _, recorder) = makeSUT(result: .failure(.emailInUse))
        fill(viewModel)
        viewModel.agreedToTerms = true

        await viewModel.createAccount()

        #expect(viewModel.errorMessage != nil)
        #expect(recorder.events.isEmpty)
        #expect(!viewModel.isBusy)
    }

    @Test func logInLinkAsksForLogin() {
        let (viewModel, _, recorder) = makeSUT()
        viewModel.showLogin()
        #expect(recorder.events == [.showLogin])
    }
}

@MainActor
struct OnboardingViewModelTests {
    @Test func turningOnAsksPermissionAndFinishes() async throws {
        let store = try SwiftDataStore.inMemory()
        let notifications = MockNotificationService()
        var finished = 0
        let viewModel = OnboardingViewModel(notifications: notifications, preferencesStore: store) { finished += 1 }

        await viewModel.turnOnNotifications()

        #expect(await notifications.requestCount == 1)
        #expect(finished == 1)
        #expect(try store.preferences().hasCompletedOnboarding)
    }

    @Test func notNowFinishesWithoutAsking() async throws {
        let store = try SwiftDataStore.inMemory()
        let notifications = MockNotificationService()
        var finished = 0
        let viewModel = OnboardingViewModel(notifications: notifications, preferencesStore: store) { finished += 1 }

        viewModel.notNow()

        #expect(await notifications.requestCount == 0)
        #expect(finished == 1)
        #expect(try store.preferences().hasCompletedOnboarding)
    }
}

@MainActor
struct SearchViewModelTests {
    private let matches = [
        SymbolMatch(symbol: "NVDA", name: "NVIDIA Corp", exchange: "NASDAQ"),
        SymbolMatch(symbol: "NVO", name: "Novo Nordisk", exchange: "NYSE"),
    ]

    @Test func searchShowsResults() async throws {
        let store = try SwiftDataStore.inMemory()
        let market = MockMarketDataService(searchResult: .success(matches))
        let viewModel = SearchViewModel(marketData: market, watchlistStore: store, preferencesStore: store, debounce: .zero)

        viewModel.query = " nv "
        await viewModel.searchNow()

        #expect(viewModel.results == matches)
        #expect(await market.searchQueries.last == "nv")
        #expect(!viewModel.showsNoResults)
    }

    @Test func offlineShowsAMessage() async throws {
        let store = try SwiftDataStore.inMemory()
        let market = MockMarketDataService(searchResult: .failure(.networkUnavailable))
        let viewModel = SearchViewModel(marketData: market, watchlistStore: store, preferencesStore: store, debounce: .zero)

        viewModel.query = "nv"
        await viewModel.searchNow()

        #expect(viewModel.results.isEmpty)
        #expect(viewModel.errorMessage != nil)
    }

    @Test func addingSavesToWatchlistAndRecents() throws {
        let store = try SwiftDataStore.inMemory()
        let viewModel = SearchViewModel(marketData: MockMarketDataService(), watchlistStore: store,
                                        preferencesStore: store, debounce: .zero)
        viewModel.load()

        viewModel.add(matches[0])
        viewModel.add(matches[0])

        #expect(try store.watchlist().map(\.symbol) == ["NVDA"])
        #expect(viewModel.isWatched("NVDA"))
        #expect(viewModel.recentSearches == ["NVDA"])
    }

    @Test func clearingTheQueryClearsResults() async throws {
        let store = try SwiftDataStore.inMemory()
        let viewModel = SearchViewModel(marketData: MockMarketDataService(searchResult: .success(matches)),
                                        watchlistStore: store, preferencesStore: store, debounce: .zero)
        viewModel.query = "nv"
        await viewModel.searchNow()
        viewModel.query = ""
        #expect(viewModel.results.isEmpty)
    }
}

@MainActor
struct AlertEditorViewModelTests {
    private func makeSUT(
        existing: PriceAlert? = nil
    ) throws -> (AlertEditorViewModel, SwiftDataStore, EventRecorder<AlertEditorViewModel.Outcome>) {
        let store = try SwiftDataStore.inMemory()
        if let existing { try store.saveAlert(existing) }
        let recorder = EventRecorder<AlertEditorViewModel.Outcome>()
        let viewModel = AlertEditorViewModel(symbol: "NVDA", name: "NVIDIA", currentPrice: 142.18,
                                             existing: existing, alertStore: store) { recorder.record($0) }
        return (viewModel, store, recorder)
    }

    @Test func newAlertSuggestsATargetAboutTwoPercentAway() throws {
        let (viewModel, _, _) = try makeSUT()
        #expect(viewModel.condition == .above)
        #expect(viewModel.value == 145.5)
        #expect(!viewModel.isEditing)

        viewModel.condition = .below
        #expect(viewModel.value == 139)
        viewModel.condition = .percentMove
        #expect(viewModel.value == 3)
    }

    @Test func stepperMovesByHalfAndNeverBelowAStep() throws {
        let (viewModel, _, _) = try makeSUT()
        viewModel.condition = .percentMove
        viewModel.increment()
        #expect(viewModel.value == 3.5)
        for _ in 0..<20 { viewModel.decrement() }
        #expect(viewModel.value == AlertEditorViewModel.step)
    }

    @Test func savingStoresTheAlertAndReportsIt() throws {
        let (viewModel, store, recorder) = try makeSUT()
        viewModel.repeatRule = .everyCrossing
        viewModel.criticalSound = true

        viewModel.save()

        let saved = try store.alerts()
        #expect(saved.count == 1)
        #expect(saved.first?.repeatRule == .everyCrossing)
        #expect(saved.first?.criticalSound == true)
        if case .saved(let alert) = recorder.events.first {
            #expect(alert.symbol == "NVDA")
        } else {
            Issue.record("Expected .saved")
        }
    }

    @Test func editingKeepsTheIDAndCanDelete() throws {
        let existing = PriceAlert(symbol: "NVDA", condition: .below, value: 120, isEnabled: false)
        let (viewModel, store, recorder) = try makeSUT(existing: existing)
        #expect(viewModel.isEditing)
        #expect(viewModel.value == 120)

        viewModel.increment()
        viewModel.save()
        let saved = try store.alerts()
        #expect(saved.map(\.id) == [existing.id])
        #expect(saved.first?.value == 120.5)
        #expect(saved.first?.isEnabled == true)

        viewModel.delete()
        #expect(try store.alerts().isEmpty)
        #expect(recorder.events.last == .deleted(existing.id))
    }

    @Test func cancelReportsCancelled() throws {
        let (viewModel, store, recorder) = try makeSUT()
        viewModel.cancel()
        #expect(recorder.events == [.cancelled])
        #expect(try store.alerts().isEmpty)
    }
}

@MainActor
struct AlertsViewModelTests {
    private func makeSUT() throws -> (AlertsViewModel, SwiftDataStore, EventRecorder<String>) {
        let store = try SwiftDataStore.inMemory()
        try store.addToWatchlist(Fixtures.entry("NVDA", name: "NVIDIA Corp"))
        try store.saveAlert(PriceAlert(symbol: "NVDA", condition: .above, value: 150))
        try store.saveAlert(PriceAlert(symbol: "NVDA", condition: .below, value: 100, isEnabled: false))
        let market = MockMarketDataService(quotes: [Fixtures.quote("NVDA", price: 144, previousClose: 140)])
        let opened = EventRecorder<String>()
        let viewModel = AlertsViewModel(alertStore: store, watchlistStore: store, marketData: market,
                                        onOpenStock: { opened.record($0) }, onAddTicker: { opened.record("+") })
        return (viewModel, store, opened)
    }

    @Test func summaryCountsAndDistance() async throws {
        let (viewModel, _, _) = try makeSUT()
        await viewModel.run()

        #expect(viewModel.activeCount == 1)
        #expect(viewModel.pausedCount == 1)
        let active = try #require(viewModel.alerts.first { $0.isEnabled })
        let paused = try #require(viewModel.alerts.first { !$0.isEnabled })
        #expect(viewModel.distanceText(for: active).contains("4.2%"))
        #expect(viewModel.distanceText(for: paused) == "Paused")
        #expect(viewModel.proximity(for: paused) == 0)
        #expect(viewModel.proximity(for: active) > 0.5)
        #expect(viewModel.name(for: "NVDA") == "NVIDIA Corp")
    }

    @Test func pausingAndDeletingAreSaved() async throws {
        let (viewModel, store, _) = try makeSUT()
        await viewModel.run()
        let active = try #require(viewModel.alerts.first { $0.isEnabled })

        viewModel.setEnabled(false, for: active)
        #expect(try store.alerts().allSatisfy { !$0.isEnabled })

        viewModel.delete(active)
        #expect(try store.alerts().count == 1)
        #expect(viewModel.alerts.count == 1)
    }

    @Test func newAlertPicksAStockThenOpensTheEditor() async throws {
        let (viewModel, _, _) = try makeSUT()
        await viewModel.run()

        viewModel.newAlertTapped()
        #expect(viewModel.isPickingStock)
        #expect(viewModel.pickableSymbols == ["NVDA"])

        await viewModel.createAlert(for: "NVDA")
        #expect(viewModel.editor?.symbol == "NVDA")
        #expect(viewModel.editor?.value == 147)
    }

    @Test func newAlertWithEmptyWatchlistOpensAddTicker() throws {
        let store = try SwiftDataStore.inMemory()
        let opened = EventRecorder<String>()
        let viewModel = AlertsViewModel(alertStore: store, watchlistStore: store, marketData: MockMarketDataService(),
                                        onOpenStock: { opened.record($0) }, onAddTicker: { opened.record("+") })
        viewModel.reload()
        viewModel.newAlertTapped()
        #expect(opened.events == ["+"])
        #expect(!viewModel.isPickingStock)
    }
}

@MainActor
struct ActivityViewModelTests {
    @Test func groupsByDayAndMarksRead() throws {
        let store = try SwiftDataStore.inMemory()
        let now = Fixtures.newYork(hour: 12)
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "America/New_York") ?? .gmt
        let today = AlertEvent(alertID: nil, symbol: "NVDA", condition: .above, threshold: 1, triggerPrice: 2,
                               referencePrice: 1, date: now.addingTimeInterval(-3_600))
        let yesterday = AlertEvent(alertID: nil, symbol: "TSLA", condition: .below, threshold: 1, triggerPrice: 1,
                                   referencePrice: 2, date: now.addingTimeInterval(-86_400))
        try store.recordEvent(today)
        try store.recordEvent(yesterday)
        let opened = EventRecorder<String>()
        let viewModel = ActivityViewModel(activityStore: store, calendar: calendar, now: { now },
                                          onOpenStock: { opened.record($0) })

        viewModel.load()

        #expect(viewModel.sections.map(\.title) == ["Today", "Yesterday"])
        #expect(viewModel.unreadCount == 2)

        viewModel.open(today)
        #expect(opened.events == ["NVDA"])
        #expect(viewModel.unreadCount == 1)

        viewModel.markAllRead()
        #expect(!viewModel.hasUnread)
        #expect(try store.events().allSatisfy(\.isRead))
    }
}

@MainActor
struct SettingsViewModelTests {
    private func makeSUT(
        status: NotificationAuthorization = .notDetermined,
        keyService: MockMarketDataKeyService = MockMarketDataKeyService()
    ) throws -> (SettingsViewModel, SwiftDataStore, MockAuthService, MockNotificationService, EventRecorder<SettingsEvent>) {
        let store = try SwiftDataStore.inMemory()
        let auth = MockAuthService(result: .success(UserSession(userID: "u", email: "ada@example.com")))
        let notifications = MockNotificationService(status: status)
        let recorder = EventRecorder<SettingsEvent>()
        let viewModel = SettingsViewModel(
            preferencesStore: store, activityStore: store, notifications: notifications, authService: auth,
            marketData: MockMarketDataService(), keyService: keyService,
            accountEmail: "ada@example.com", appVersion: "1.0 (1)",
            onEvent: { recorder.record($0) }
        )
        return (viewModel, store, auth, notifications, recorder)
    }

    @Test func changesAreSaved() async throws {
        let (viewModel, store, _, _, _) = try makeSUT()
        await viewModel.load()

        viewModel.setMuteOnWeekends(false)
        viewModel.setRetention(days: 90)
        viewModel.setRetention(days: 12)
        viewModel.setQuietHours(enabled: true, startMinutes: 22 * 60, endMinutes: 6 * 60)

        let saved = try store.preferences()
        #expect(!saved.muteOnWeekends)
        #expect(saved.historyRetentionDays == 90)
        #expect(saved.quietStartMinutes == 22 * 60)
        #expect(viewModel.retentionText == "90 days")
    }

    @Test func requestingNotificationsOnlyAsksOnce() async throws {
        let (viewModel, _, _, notifications, _) = try makeSUT()
        await viewModel.load()

        await viewModel.requestNotifications()
        await viewModel.requestNotifications()

        #expect(await notifications.requestCount == 1)
        #expect(viewModel.notificationStatus == .authorized)
    }

    @Test func clearHistoryDeletesEvents() throws {
        let (viewModel, store, _, _, _) = try makeSUT()
        try store.recordEvent(AlertEvent(alertID: nil, symbol: "A", condition: .above, threshold: 1,
                                         triggerPrice: 1, referencePrice: nil, date: .now))
        viewModel.clearHistory()
        #expect(try store.events().isEmpty)
        #expect(viewModel.confirmationMessage != nil)
    }

    @Test func signOutCallsTheServiceAndReports() async throws {
        let (viewModel, _, auth, _, recorder) = try makeSUT()
        await viewModel.signOut()
        #expect(await auth.signOutCount == 1)
        #expect(recorder.events == [.signedOut])
    }

    @Test func quietHoursTextWhenOff() async throws {
        let (viewModel, _, _, _, _) = try makeSUT()
        await viewModel.load()
        viewModel.setQuietHours(enabled: false, startMinutes: 0, endMinutes: 0)
        #expect(viewModel.quietHoursText == "Off")
    }
}

@MainActor
struct SettingsAPIKeyTests {
    private func makeSUT(_ keys: MockMarketDataKeyService) throws -> SettingsViewModel {
        let store = try SwiftDataStore.inMemory()
        return SettingsViewModel(
            preferencesStore: store, activityStore: store, notifications: MockNotificationService(),
            authService: MockAuthService(result: .success(UserSession(userID: "u", email: "a@b.c"))),
            marketData: MockMarketDataService(), keyService: keys,
            accountEmail: "a@b.c", appVersion: "1.0 (1)", onEvent: { _ in }
        )
    }

    @Test func loadShowsWhichKeysAreSaved() async throws {
        let viewModel = try makeSUT(MockMarketDataKeyService(saved: [.finnhub]))
        await viewModel.load()
        #expect(viewModel.savedKeys == [.finnhub])
        #expect(viewModel.keyStatusText(for: .finnhub) == "Saved")
        #expect(viewModel.keyStatusText(for: .polygon) == "Not set")
    }

    @Test func savingAKeyClosesTheSheetAndConfirms() async throws {
        let keys = MockMarketDataKeyService()
        let viewModel = try makeSUT(keys)
        await viewModel.load()

        viewModel.editKey(for: .polygon)
        viewModel.keyDraft = "pk_123"
        await viewModel.saveKey()

        #expect(keys.savedKeys == ["pk_123"])
        #expect(viewModel.savedKeys == [.polygon])
        #expect(viewModel.editingKeyFor == nil)
        #expect(viewModel.keyDraft.isEmpty)
        #expect(viewModel.confirmationMessage == "Polygon key saved.")
    }

    @Test func rejectedKeyKeepsTheSheetOpenWithTheReason() async throws {
        let viewModel = try makeSUT(MockMarketDataKeyService(saveError: .rejected(.invalidAPIKey(.finnhub))))
        viewModel.editKey(for: .finnhub)
        viewModel.keyDraft = "nope"

        await viewModel.saveKey()

        #expect(viewModel.editingKeyFor == .finnhub)
        #expect(viewModel.keyErrorMessage == "Finnhub didn't accept that API key. Check it in Settings.")
        #expect(viewModel.savedKeys.isEmpty)
        #expect(!viewModel.isSavingKey)
    }

    @Test func editingStartsBlankAndCancelClears() throws {
        let viewModel = try makeSUT(MockMarketDataKeyService(saved: [.finnhub]))
        viewModel.editKey(for: .finnhub)
        #expect(viewModel.keyDraft.isEmpty)
        viewModel.keyDraft = "half typed"
        viewModel.cancelKeyEdit()
        #expect(viewModel.editingKeyFor == nil)
        #expect(viewModel.keyDraft.isEmpty)
    }

    @Test func removingAKeyUpdatesStatus() async throws {
        let viewModel = try makeSUT(MockMarketDataKeyService(saved: [.finnhub, .polygon]))
        await viewModel.load()
        viewModel.removeKey(for: .polygon)
        #expect(viewModel.savedKeys == [.finnhub])
        #expect(viewModel.confirmationMessage == "Polygon key removed.")
    }
}

@MainActor
struct StockDetailViewModelTests {
    private func makeSUT() throws -> (StockDetailViewModel, SwiftDataStore) {
        let store = try SwiftDataStore.inMemory()
        try store.saveAlert(PriceAlert(symbol: "NVDA", condition: .above, value: 145))
        try store.saveAlert(PriceAlert(symbol: "AAPL", condition: .above, value: 300))
        let market = MockMarketDataService(
            quotes: [Fixtures.quote("NVDA", price: 142.18, previousClose: 137.48, name: "NVIDIA Corp")],
            history: [PricePoint(date: .now, price: 140), PricePoint(date: .now, price: 142)]
        )
        let viewModel = StockDetailViewModel(symbol: "NVDA", marketData: market, watchlistStore: store,
                                             alertStore: store, onShowAllAlerts: {})
        return (viewModel, store)
    }

    @Test func loadsQuoteHistoryStatsAndOwnAlerts() async throws {
        let (viewModel, _) = try makeSUT()
        await viewModel.run()

        #expect(viewModel.quote?.name == "NVIDIA Corp")
        #expect(viewModel.history.count == 2)
        #expect(viewModel.stats.count == 6)
        #expect(viewModel.alerts.map(\.symbol) == ["NVDA"])
        #expect(viewModel.chartAlertLabel == "Alert ≥ $145.00")
        #expect(viewModel.changeText?.hasPrefix("▲") == true)
    }

    @Test func watchlistToggle() async throws {
        let (viewModel, store) = try makeSUT()
        await viewModel.run()
        #expect(!viewModel.isWatched)

        viewModel.toggleWatchlist()
        #expect(viewModel.isWatched)
        #expect(try store.watchlist().map(\.symbol) == ["NVDA"])

        viewModel.toggleWatchlist()
        #expect(try store.watchlist().isEmpty)
    }

    @Test func createAlertOpensEditorAndClosesOnFinish() async throws {
        let (viewModel, _) = try makeSUT()
        await viewModel.run()

        viewModel.createAlert()
        let editor = try #require(viewModel.editor)
        #expect(editor.symbol == "NVDA")

        editor.save()
        #expect(viewModel.editor == nil)
        #expect(viewModel.alerts.count == 2)
    }
}

@MainActor
struct DashboardCardViewModelTests {
    @Test func myStocksLoadsAndSorts() async throws {
        let store = try SwiftDataStore.inMemory()
        try store.addToWatchlist(Fixtures.entry("ZZZ", addedAt: .now.addingTimeInterval(-10)))
        try store.addToWatchlist(Fixtures.entry("AAA"))
        try store.saveAlert(PriceAlert(symbol: "AAA", condition: .above, value: 1))
        let market = MockMarketDataService(quotes: [
            Fixtures.quote("ZZZ", price: 110, previousClose: 100),
            Fixtures.quote("AAA", price: 90, previousClose: 100),
        ])
        let selected = EventRecorder<String>()
        let viewModel = MyStocksCardViewModel(watchlistStore: store, alertStore: store, marketData: market,
                                              onSelect: { selected.record($0) }, onAdd: {})

        await viewModel.run()

        #expect(viewModel.sortedEntries.map(\.symbol) == ["ZZZ", "AAA"])
        viewModel.sortOrder = .symbol
        #expect(viewModel.sortedEntries.map(\.symbol) == ["AAA", "ZZZ"])
        viewModel.sortOrder = .change
        #expect(viewModel.sortedEntries.map(\.symbol) == ["ZZZ", "AAA"])
        #expect(viewModel.alertedSymbols == ["AAA"])
        #expect(viewModel.priceText(for: "AAA") == "$90.00")

        viewModel.select("AAA")
        #expect(selected.events == ["AAA"])

        viewModel.remove("ZZZ")
        #expect(try store.watchlist().map(\.symbol) == ["AAA"])
    }

    @Test func downsampleKeepsEnds() {
        let values = (0..<100).map(Double.init)
        let small = MyStocksCardViewModel.downsample(values, to: 5)
        #expect(small.count == 5)
        #expect(small.first == 0)
        #expect(small.last == 99)
    }

    @Test func nearTriggerListsOnlyCloseEnabledAlerts() async throws {
        let store = try SwiftDataStore.inMemory()
        try store.saveAlert(PriceAlert(symbol: "NVDA", condition: .above, value: 101))
        try store.saveAlert(PriceAlert(symbol: "TSLA", condition: .below, value: 50))
        try store.saveAlert(PriceAlert(symbol: "AMD", condition: .above, value: 100.5, isEnabled: false))
        let market = MockMarketDataService(quotes: [
            Fixtures.quote("NVDA", price: 100, previousClose: 99),
            Fixtures.quote("TSLA", price: 100, previousClose: 99),
            Fixtures.quote("AMD", price: 100, previousClose: 99),
        ])
        let viewModel = NearTriggerCardViewModel(alertStore: store, marketData: market, onShowAlerts: {})

        await viewModel.run()

        #expect(viewModel.nearAlerts.map(\.alert.symbol) == ["NVDA"])
        #expect(viewModel.headline == "1 alert near trigger")
    }

    @Test func marketStatusText() {
        let open = MarketStatusCardViewModel(marketData: MockMarketDataService(), now: { Fixtures.newYork(hour: 11) })
        #expect(open.status.isOpen)
        #expect(open.statusText.hasPrefix("Market open"))

        let closed = MarketStatusCardViewModel(marketData: MockMarketDataService(), now: { Fixtures.newYork(hour: 20) })
        #expect(closed.statusText.hasPrefix("Market closed"))
        #expect(closed.sourceText == "Sample data · add API keys in Settings")
    }
}
