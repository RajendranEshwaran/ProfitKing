import Foundation
import Observation

/// State for New alert / Edit alert.
@Observable
@MainActor
final class AlertEditorViewModel {
    /// What the editor reports when it closes.
    enum Outcome: Equatable {
        case saved(PriceAlert)
        case deleted(UUID)
        case cancelled
    }

    /// The main choice in the condition picker. Percent alerts also have a `Direction`.
    enum Kind: CaseIterable {
        case above, below, percent

        var label: String {
            switch self {
            case .above: String(localized: "Price above")
            case .below: String(localized: "Price below")
            case .percent: String(localized: "% move")
            }
        }
    }

    /// Which way the price has to move for a percent alert.
    enum Direction: CaseIterable {
        case either, rise, drop

        var label: String {
            switch self {
            case .either: String(localized: "Up or down")
            case .rise: String(localized: "Up")
            case .drop: String(localized: "Down")
            }
        }
    }

    /// Price steps by this many dollars; percent moves by this many points.
    static let step = 0.5

    let symbol: String
    let name: String
    let isEditing: Bool
    var condition: AlertCondition {
        didSet {
            // Changing only the direction of a percent alert keeps its size.
            if condition != oldValue, !(condition.isPercent && oldValue.isPercent) { resetValueForCondition() }
        }
    }
    private(set) var value: Double
    var repeatRule: AlertRepeat
    var marketHoursOnly: Bool
    var criticalSound: Bool
    /// Whether the alert stops at `endDate`.
    var stopsAtEndDate: Bool
    /// The end date the alert came with, or nil if it has none.
    let endDate: Date?
    private(set) var errorMessage: String?

    private let existing: PriceAlert?
    private let currentPrice: Double?
    private let alertStore: any AlertStore
    private let onFinish: (Outcome) -> Void

    /// - Parameters:
    ///   - symbol: The stock.
    ///   - name: Company name, for the header.
    ///   - currentPrice: Latest price, used to suggest a target. Nil if unknown.
    ///   - existing: The alert to edit, or nil for a new one.
    ///   - template: Starting values for a new alert, as one the user described in words.
    ///   - alertStore: Where alerts are saved.
    ///   - onFinish: Called once with the result.
    init(
        symbol: String,
        name: String,
        currentPrice: Double?,
        existing: PriceAlert? = nil,
        template: PriceAlert? = nil,
        alertStore: any AlertStore,
        onFinish: @escaping (Outcome) -> Void
    ) {
        self.symbol = symbol
        self.name = name
        self.currentPrice = currentPrice
        self.existing = existing
        self.isEditing = existing != nil
        self.alertStore = alertStore
        self.onFinish = onFinish
        let source = existing ?? template
        let condition = source?.condition ?? .above
        self.condition = condition
        self.value = source?.value ?? Self.suggestedValue(for: condition, price: currentPrice)
        self.repeatRule = source?.repeatRule ?? .oncePerDay
        self.marketHoursOnly = source?.marketHoursOnly ?? true
        self.criticalSound = source?.criticalSound ?? false
        // Saving turns the alert back on, so an end date that has passed no longer applies.
        let endDate = source?.hasEnded(at: .now) == true ? nil : source?.activeUntil
        self.endDate = endDate
        self.stopsAtEndDate = endDate != nil
    }

    var kind: Kind {
        get {
            switch condition {
            case .above: .above
            case .below: .below
            case .percentMove, .percentRise, .percentDrop: .percent
            }
        }
        set {
            guard newValue != kind else { return }
            switch newValue {
            case .above: condition = .above
            case .below: condition = .below
            case .percent: condition = .percentMove
            }
        }
    }

    /// Only meaningful while `kind` is `.percent`.
    var direction: Direction {
        get {
            switch condition {
            case .percentRise: .rise
            case .percentDrop: .drop
            case .above, .below, .percentMove: .either
            }
        }
        set {
            guard condition.isPercent else { return }
            switch newValue {
            case .either: condition = .percentMove
            case .rise: condition = .percentRise
            case .drop: condition = .percentDrop
            }
        }
    }

    /// "Feb 23", for the end-date switch.
    var endDayText: String? { endDate.map(MarketCalendar().shortDay) }

    var title: String {
        isEditing ? String(localized: "Edit alert") : String(localized: "New alert")
    }

    var valueLabel: String {
        condition.isPercent ? String(localized: "Move size") : String(localized: "Target price")
    }

    var valueText: String {
        condition.isPercent ? PriceFormat.unsignedPercent(value) : PriceFormat.price(value)
    }

    /// One line explaining what will happen, as "Alerts when NVDA trades at or above $145.00 (2.0% away)."
    var helperText: String {
        let distance: String? = currentPrice.map { price in
            let probe = PriceAlert(symbol: symbol, condition: condition, value: value)
            return PriceFormat.unsignedPercent(probe.distancePercent(price: price, previousClose: price))
        }
        switch condition {
        case .above:
            let base = String(localized: "Alerts when \(symbol) trades at or above \(PriceFormat.price(value))")
            return distance.map { base + String(localized: " (\($0) away).") } ?? base + "."
        case .below:
            let base = String(localized: "Alerts when \(symbol) trades at or below \(PriceFormat.price(value))")
            return distance.map { base + String(localized: " (\($0) away).") } ?? base + "."
        case .percentMove:
            return String(localized: "Alerts when \(symbol) moves \(PriceFormat.unsignedPercent(value)) up or down from yesterday's close.")
        case .percentRise:
            return String(localized: "Alerts when \(symbol) rises \(PriceFormat.unsignedPercent(value)) from yesterday's close.")
        case .percentDrop:
            return String(localized: "Alerts when \(symbol) drops \(PriceFormat.unsignedPercent(value)) from yesterday's close.")
        }
    }

    var canSave: Bool { value > 0 }

    func increment() {
        value = Self.rounded(value + Self.step)
    }

    func decrement() {
        value = max(Self.step, Self.rounded(value - Self.step))
    }

    func save() {
        guard canSave else { return }
        let alert = PriceAlert(
            id: existing?.id ?? UUID(),
            symbol: symbol,
            condition: condition,
            value: value,
            repeatRule: repeatRule,
            marketHoursOnly: marketHoursOnly,
            criticalSound: criticalSound,
            isEnabled: true,
            createdAt: existing?.createdAt ?? .now,
            lastTriggeredAt: existing?.condition == condition && existing?.value == value ? existing?.lastTriggeredAt : nil,
            activeUntil: stopsAtEndDate ? endDate : nil
        )
        do {
            try alertStore.saveAlert(alert)
            onFinish(.saved(alert))
        } catch {
            errorMessage = String(localized: "Couldn't save the alert. Try again.")
        }
    }

    func delete() {
        guard let existing else { return }
        do {
            try alertStore.deleteAlert(id: existing.id)
            onFinish(.deleted(existing.id))
        } catch {
            errorMessage = String(localized: "Couldn't delete the alert. Try again.")
        }
    }

    func cancel() {
        onFinish(.cancelled)
    }

    private func resetValueForCondition() {
        value = Self.suggestedValue(for: condition, price: currentPrice)
    }

    /// A sensible starting target: about 2% from the current price, or a 3% move.
    static func suggestedValue(for condition: AlertCondition, price: Double?) -> Double {
        switch condition {
        case .percentMove, .percentRise, .percentDrop:
            return 3
        case .above:
            guard let price else { return 100 }
            return rounded((price * 1.02 / step).rounded(.up) * step)
        case .below:
            guard let price else { return 100 }
            return max(step, rounded((price * 0.98 / step).rounded(.down) * step))
        }
    }

    private static func rounded(_ value: Double) -> Double {
        (value * 100).rounded() / 100
    }
}
