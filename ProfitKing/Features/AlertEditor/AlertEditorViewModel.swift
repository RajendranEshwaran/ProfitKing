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

    /// Price steps by this many dollars; percent moves by this many points.
    static let step = 0.5

    let symbol: String
    let name: String
    let isEditing: Bool
    var condition: AlertCondition {
        didSet {
            if condition != oldValue { resetValueForCondition() }
        }
    }
    private(set) var value: Double
    var repeatRule: AlertRepeat
    var marketHoursOnly: Bool
    var criticalSound: Bool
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
    ///   - alertStore: Where alerts are saved.
    ///   - onFinish: Called once with the result.
    init(
        symbol: String,
        name: String,
        currentPrice: Double?,
        existing: PriceAlert? = nil,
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
        let condition = existing?.condition ?? .above
        self.condition = condition
        self.value = existing?.value ?? Self.suggestedValue(for: condition, price: currentPrice)
        self.repeatRule = existing?.repeatRule ?? .oncePerDay
        self.marketHoursOnly = existing?.marketHoursOnly ?? true
        self.criticalSound = existing?.criticalSound ?? false
    }

    var title: String {
        isEditing ? String(localized: "Edit alert") : String(localized: "New alert")
    }

    var valueLabel: String {
        condition == .percentMove ? String(localized: "Move size") : String(localized: "Target price")
    }

    var valueText: String {
        condition == .percentMove ? PriceFormat.unsignedPercent(value) : PriceFormat.price(value)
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
            lastTriggeredAt: existing?.condition == condition && existing?.value == value ? existing?.lastTriggeredAt : nil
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
        case .percentMove:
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
