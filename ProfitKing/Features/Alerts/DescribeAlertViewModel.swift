import Foundation
import Observation

/// State for the "Describe an alert" card: a sentence, and the alert it was understood as.
@Observable
@MainActor
final class DescribeAlertViewModel {
    /// An understood alert, waiting for the user to add or edit it.
    struct Draft: Equatable {
        let alert: PriceAlert
        let name: String
        let currentPrice: Double
        /// What to show as the stock: the ticker, plus the company name if the user didn't type the ticker.
        let stockText: String
    }

    enum Phase: Equatable {
        case idle
        case reading
        case understood(Draft)
        case failed(String)
    }

    /// One line of the understood alert.
    struct Detail: Equatable, Identifiable {
        var id: String { label }
        let label: String
        let value: String
    }

    /// The sentence. Editing it discards the last result, which no longer matches.
    var text = "" {
        didSet {
            guard text != oldValue else { return }
            requestID += 1
            phase = .idle
        }
    }
    private(set) var phase = Phase.idle
    /// Example sentences about the user's own stocks.
    private(set) var suggestions: [String] = []
    private(set) var availability: AlertInterpreterAvailability

    private let interpreter: any AlertInterpreter
    private let marketData: any MarketDataService
    private let alertStore: any AlertStore
    private let watchlistStore: any WatchlistStore
    private let onAdded: () -> Void
    private let onEdit: (Draft) -> Void
    /// Changes with every request and edit, so a late answer to an old sentence is dropped.
    private var requestID = 0

    /// - Parameters:
    ///   - onAdded: Called after the alert is saved.
    ///   - onEdit: Called to open the draft in the alert editor.
    init(
        interpreter: any AlertInterpreter,
        marketData: any MarketDataService,
        alertStore: any AlertStore,
        watchlistStore: any WatchlistStore,
        onAdded: @escaping () -> Void,
        onEdit: @escaping (Draft) -> Void
    ) {
        self.interpreter = interpreter
        self.marketData = marketData
        self.alertStore = alertStore
        self.watchlistStore = watchlistStore
        self.onAdded = onAdded
        self.onEdit = onEdit
        availability = interpreter.availability
    }

    /// Hidden on devices that can never run the model.
    var isVisible: Bool { availability != .unsupportedDevice }

    /// Why the card can't be used right now, or nil if it can.
    var unavailableMessage: String? {
        switch availability {
        case .available, .unsupportedDevice: nil
        case .turnedOff: String(localized: "Turn on Apple Intelligence in iOS Settings to describe alerts in your own words.")
        case .notReady: String(localized: "Apple Intelligence is still getting ready. Try again later.")
        }
    }

    var canSubmit: Bool {
        phase != .reading && !text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }

    /// The understood alert, line by line.
    func details(of draft: Draft) -> [Detail] {
        let alert = draft.alert
        var details = [
            Detail(label: String(localized: "Stock"), value: draft.stockText),
            Detail(label: String(localized: "Condition"), value: alert.condition.phrase(value: alert.value)),
        ]
        if alert.condition.isPercent {
            details.append(Detail(label: String(localized: "Measured from"), value: String(localized: "Previous close")))
        }
        let active = alert.endDayText.map { String(localized: "Until \($0) earnings report") }
            ?? String(localized: "Until you turn it off")
        details.append(Detail(label: String(localized: "Active"), value: active))
        details.append(Detail(label: String(localized: "Repeat"), value: alert.repeatRule.optionLabel))
        return details
    }

    /// Updates the examples and whether the model can run.
    func reload() {
        availability = interpreter.availability
        let watched = ((try? watchlistStore.watchlist()) ?? []).map(\.symbol)
        let symbols = watched + ["NVDA", "AAPL", "TSLA"].filter { !watched.contains($0) }
        suggestions = [
            String(localized: "Tell me if \(symbols[0]) drops 5% before earnings"),
            String(localized: "Alert me when \(symbols[1]) rises 3%"),
            String(localized: "Tell me every time \(symbols[2]) moves 2%"),
        ]
    }

    func useSuggestion(_ suggestion: String) async {
        text = suggestion
        await submit()
    }

    /// Reads the sentence and looks up the stock.
    func submit() async {
        guard canSubmit else { return }
        requestID += 1
        let request = requestID
        let sentence = text
        phase = .reading
        let result = await draft(for: sentence)
        guard request == requestID else { return }
        phase = result
    }

    func add() {
        guard case .understood(let draft) = phase else { return }
        do {
            try alertStore.saveAlert(draft.alert)
            reset()
            onAdded()
        } catch {
            phase = .failed(String(localized: "Couldn't save the alert. Try again."))
        }
    }

    func edit() {
        guard case .understood(let draft) = phase else { return }
        onEdit(draft)
    }

    func reset() {
        text = ""
        phase = .idle
    }

    private func draft(for sentence: String) async -> Phase {
        do {
            let request = try await interpreter.interpret(sentence)
            guard let quote = try await quote(for: request.stock) else {
                return .failed(String(localized: "Couldn't find a stock called \(request.stock). Try its ticker."))
            }
            var end: Date?
            if request.endsAtEarnings {
                end = try await marketData.nextEarnings(for: quote.symbol)
                guard end != nil else {
                    return .failed(String(localized: "No earnings date is scheduled for \(quote.symbol) yet. Try again without “earnings”."))
                }
            }
            let alert = PriceAlert(symbol: quote.symbol, condition: request.condition, value: request.value,
                                   repeatRule: request.repeatRule ?? .once, activeUntil: end)
            let typedTicker = sentence.uppercased().split { !$0.isLetter && !$0.isNumber && $0 != "." }.contains { $0 == quote.symbol }
            return .understood(Draft(
                alert: alert, name: quote.name, currentPrice: quote.price,
                stockText: typedTicker ? quote.symbol : "\(quote.name) (\(quote.symbol))"
            ))
        } catch let error as AlertInterpreterError {
            return .failed(error.userMessage)
        } catch let error as MarketDataError {
            return .failed(error.userMessage)
        } catch {
            return .failed(AlertInterpreterError.failed.userMessage)
        }
    }

    /// The quote for a ticker, or for the best search match if `stock` isn't one.
    private func quote(for stock: String) async throws(MarketDataError) -> Quote? {
        let symbol = stock.uppercased()
        if !symbol.contains(" "), let quote = try await marketData.quotes(for: [symbol]).first { return quote }
        guard let match = try await marketData.search(stock).first else { return nil }
        return try await marketData.quotes(for: [match.symbol]).first
    }
}
