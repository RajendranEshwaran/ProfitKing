import Foundation
import Testing
@testable import ProfitKing

struct AlertPhraseReaderTests {
    @Test(arguments: [
        ("NVDA drops 5% before earnings", AlertPhraseReader.Amount.percent(5)),
        ("rises 2.5 percent", .percent(2.5)),
        ("drops five percent", .percent(5)),
        ("goes above $1,250.50", .price(1250.5, isAbove: true)),
        ("is under 120", .price(120, isAbove: false)),
        ("drops to $9", .price(9, isAbove: nil)),
        ("falls $5", .dollarMove(5)),
    ])
    func amounts(sentence: String, expected: AlertPhraseReader.Amount) {
        #expect(AlertPhraseReader(sentence).amount == expected)
    }

    @Test func noAmount() {
        #expect(AlertPhraseReader("Should I buy Tesla?").amount == nil)
    }

    @Test func frequency() {
        #expect(AlertPhraseReader("every time it moves 2%").repeatRule == .everyCrossing)
        #expect(AlertPhraseReader("once a day when it moves 2%").repeatRule == .oncePerDay)
        #expect(AlertPhraseReader("tell me once if it moves 2%").repeatRule == .once)
        #expect(AlertPhraseReader("if it moves 2%").repeatRule == nil)
    }

    @Test func endsAndReferences() {
        #expect(AlertPhraseReader("drops 5% before earnings").endsAtEarnings)
        #expect(AlertPhraseReader("drops 5% before Friday").hasOtherEnd)
        #expect(!AlertPhraseReader("drops 5%").hasOtherEnd)
        #expect(AlertPhraseReader("drops 5% from its high").hasOtherReference)
        #expect(AlertPhraseReader("moves 2%").isEitherWay)
        #expect(!AlertPhraseReader("moves up 2%").isEitherWay)
    }
}

struct OnDeviceAlertInterpreterTests {
    private func interpret(
        _ sentence: String, stock: String = "NVDA", direction: OnDeviceAlertInterpreter.Direction
    ) throws -> AlertInterpretation {
        try OnDeviceAlertInterpreter.interpretation(
            of: .init(stock: stock, direction: direction), phrases: AlertPhraseReader(sentence)
        )
    }

    @Test func combinesTheModelWithTheWords() throws {
        #expect(try interpret("Tell me if NVDA drops 5% before earnings", direction: .down)
            == AlertInterpretation(stock: "NVDA", condition: .percentDrop, value: 5, repeatRule: nil, endsAtEarnings: true))
        #expect(try interpret("NVDA drops to $90", direction: .down).condition == .below)
        // The words win over a wrong direction from the model.
        #expect(try interpret("NVDA moves 2%", direction: .up).condition == .percentMove)
        #expect(try interpret("NVDA is above 200", direction: .down).condition == .above)
    }

    @Test func refusesWhatAlertsCannotDo() {
        #expect(throws: AlertInterpreterError.unsupported(.dollarMove)) { try interpret("NVDA drops $5", direction: .down) }
        #expect(throws: AlertInterpreterError.unsupported(.endDate)) { try interpret("NVDA drops 5% by Friday", direction: .down) }
        #expect(throws: AlertInterpreterError.unsupported(.reference)) { try interpret("NVDA drops 5% from its high", direction: .down) }
        #expect(throws: AlertInterpreterError.unsupported(.direction)) { try interpret("NVDA gets to 150", direction: .either) }
        #expect(throws: AlertInterpreterError.notUnderstood) { try interpret("drops 5%", stock: " ", direction: .down) }
    }
}

struct DirectionalAlertTests {
    private let evaluator = AlertEvaluator()
    private let midday = Fixtures.newYork(hour: 12)

    private func fires(_ alert: PriceAlert, at price: Double, on date: Date? = nil) -> Bool {
        evaluator.shouldTrigger(alert, previousPrice: nil, price: price, previousClose: 100, at: date ?? midday)
    }

    @Test func riseAndDropFireOneWayOnly() {
        let drop = PriceAlert(symbol: "N", condition: .percentDrop, value: 5)
        #expect(fires(drop, at: 95))
        #expect(!fires(drop, at: 96))
        #expect(!fires(drop, at: 110))
        let rise = PriceAlert(symbol: "N", condition: .percentRise, value: 5)
        #expect(fires(rise, at: 105))
        #expect(!fires(rise, at: 90))
        #expect(abs(drop.distancePercent(price: 102, previousClose: 100) - 7) < 0.0001)
    }

    @Test func endedAlertsDoNotFire() {
        let alert = PriceAlert(symbol: "N", condition: .percentDrop, value: 5, activeUntil: midday)
        #expect(fires(alert, at: 90, on: midday.addingTimeInterval(-60)))
        #expect(!fires(alert, at: 90, on: midday))
    }
}

struct FinnhubEarningsTests {
    private func next(_ reports: String) async throws -> Date? {
        let http = StubHTTPClient(["/calendar/earnings": .init(status: 200, body: #"{"earningsCalendar":[\#(reports)]}"#)])
        return try await FinnhubClient(apiKey: "k", http: http, now: { Fixtures.newYork(hour: 12) }).nextEarnings(for: "NVDA")
    }

    @Test func afterCloseReportsCountFromTheClose() async throws {
        let date = try await next(#"{"symbol":"NVDA","date":"2026-10-15","hour":"amc"},{"symbol":"NVDA","date":"2026-12-01","hour":"bmo"}"#)
        #expect(date == Fixtures.newYork(hour: 16, weekday: 15))
    }

    @Test func otherReportsCountFromTheStartOfTheDay() async throws {
        #expect(try await next(#"{"symbol":"NVDA","date":"2026-10-15","hour":""}"#) == Fixtures.newYork(hour: 0, weekday: 15))
    }

    @Test func pastOrMissingReportsGiveNil() async throws {
        #expect(try await next(#"{"symbol":"NVDA","date":"2026-10-14","hour":"bmo"}"#) == nil)
        #expect(try await next("") == nil)
    }
}

@MainActor
struct DescribeAlertViewModelTests {
    private let earnings = Date.now.addingTimeInterval(20 * 86_400)

    private func makeSUT(
        _ result: Result<AlertInterpretation, AlertInterpreterError>,
        availability: AlertInterpreterAvailability = .available,
        hasEarnings: Bool = true
    ) throws -> (AlertsViewModel, DescribeAlertViewModel, SwiftDataStore) {
        let store = try SwiftDataStore.inMemory()
        try store.addToWatchlist(Fixtures.entry("AMD"))
        let market = MockMarketDataService(
            quotes: [Fixtures.quote("NVDA", price: 144, previousClose: 140, name: "NVIDIA Corp")],
            searchResult: .success([SymbolMatch(symbol: "NVDA", name: "NVIDIA Corp", exchange: "US")]),
            earnings: hasEarnings ? ["NVDA": earnings] : [:]
        )
        let alerts = AlertsViewModel(
            alertStore: store, watchlistStore: store, marketData: market,
            interpreter: MockAlertInterpreter(availability: availability, result: result),
            onOpenStock: { _ in }, onAddTicker: {}
        )
        return (alerts, alerts.describe, store)
    }

    private func drop(stock: String = "NVDA", endsAtEarnings: Bool = true) -> AlertInterpretation {
        AlertInterpretation(stock: stock, condition: .percentDrop, value: 5, repeatRule: nil, endsAtEarnings: endsAtEarnings)
    }

    @Test func understoodAlertIsShownThenAdded() async throws {
        let (alerts, viewModel, store) = try makeSUT(.success(drop()))
        viewModel.text = "Tell me if NVDA drops 5% before earnings"
        await viewModel.submit()

        guard case .understood(let draft) = viewModel.phase else { Issue.record("\(viewModel.phase)"); return }
        let details = viewModel.details(of: draft).map(\.value)
        #expect(details.prefix(3) == ["NVDA", "Drops 5%", "Previous close"])
        #expect(details.last == "Once, then turn off")
        #expect(try store.alerts().isEmpty)

        let refreshID = alerts.refreshID
        viewModel.add()
        viewModel.add()
        let saved = try store.alerts()
        #expect(saved.count == 1)
        #expect(saved.first?.condition == .percentDrop)
        #expect(saved.first?.activeUntil == earnings)
        #expect(viewModel.text.isEmpty)
        #expect(alerts.refreshID == refreshID + 1)
    }

    @Test func companyNamesAreLookedUpAndShown() async throws {
        let (_, viewModel, _) = try makeSUT(.success(drop(stock: "Nvidia Corp", endsAtEarnings: false)))
        await viewModel.useSuggestion("Tell me if Nvidia drops 5%")
        guard case .understood(let draft) = viewModel.phase else { Issue.record("\(viewModel.phase)"); return }
        #expect(draft.stockText == "NVIDIA Corp (NVDA)")
        #expect(draft.alert.activeUntil == nil)
    }

    @Test func failuresExplainThemselves() async throws {
        let (_, viewModel, _) = try makeSUT(.failure(.unsupported(.dollarMove)))
        await viewModel.useSuggestion("NVDA drops $5")
        #expect(viewModel.phase == .failed(AlertInterpreterError.unsupported(.dollarMove).userMessage))

        let (_, noDate, _) = try makeSUT(.success(drop()), hasEarnings: false)
        await noDate.useSuggestion("NVDA drops 5% before earnings")
        guard case .failed(let message) = noDate.phase else { Issue.record("\(noDate.phase)"); return }
        #expect(message.contains("No earnings date"))
    }

    @Test func editingTheSentenceDiscardsTheResult() async throws {
        let (_, viewModel, _) = try makeSUT(.success(drop()))
        await viewModel.useSuggestion("NVDA drops 5%")
        viewModel.text += " now"
        #expect(viewModel.phase == .idle)
    }

    @Test func editDetailsOpensAPrefilledNewAlert() async throws {
        let (alerts, viewModel, store) = try makeSUT(.success(drop()))
        await viewModel.useSuggestion("NVDA drops 5%")
        viewModel.edit()

        let editor = try #require(alerts.editor)
        #expect(!editor.isEditing)
        #expect(editor.kind == .percent)
        #expect(editor.direction == .drop)
        #expect(editor.value == 5)
        #expect(editor.stopsAtEndDate)
        editor.direction = .rise
        #expect(editor.value == 5)
        editor.stopsAtEndDate = false
        editor.save()

        #expect(alerts.editor == nil)
        #expect(viewModel.phase == .idle)
        #expect(try store.alerts().first?.condition == .percentRise)
        #expect(try store.alerts().first?.activeUntil == nil)
    }

    @Test func availabilityAndSuggestions() throws {
        let (_, hidden, _) = try makeSUT(.failure(.failed), availability: .unsupportedDevice)
        #expect(!hidden.isVisible)
        let (_, off, _) = try makeSUT(.failure(.failed), availability: .turnedOff)
        #expect(off.isVisible)
        #expect(off.unavailableMessage != nil)
        off.reload()
        #expect(off.suggestions.first == "Tell me if AMD drops 5% before earnings")
    }

    @Test func turningOnAnEndedAlertClearsItsEnd() async throws {
        let (alerts, _, store) = try makeSUT(.failure(.failed))
        try store.saveAlert(PriceAlert(symbol: "NVDA", condition: .above, value: 1, isEnabled: false,
                                       activeUntil: .now.addingTimeInterval(-60)))
        alerts.reload()
        alerts.setEnabled(true, for: try #require(alerts.alerts.first))
        #expect(try store.alerts().first?.activeUntil == nil)
    }

    @Test func monitorPausesEndedAlerts() throws {
        let store = try SwiftDataStore.inMemory()
        try store.saveAlert(PriceAlert(symbol: "A", condition: .above, value: 1, activeUntil: .now.addingTimeInterval(-60)))
        try store.saveAlert(PriceAlert(symbol: "B", condition: .above, value: 1, activeUntil: .now.addingTimeInterval(600)))
        AlertMonitor(marketData: MockMarketDataService(), alertStore: store, activityStore: store,
                     preferencesStore: store, notifications: MockNotificationService()).pauseEndedAlerts()
        #expect(try store.alerts().filter(\.isEnabled).map(\.symbol) == ["B"])
    }
}
