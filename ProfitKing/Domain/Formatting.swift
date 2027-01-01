import Foundation

/// Formats prices, changes and volumes the same way on every screen.
nonisolated enum PriceFormat {
    /// "$142.18"
    static func price(_ value: Double) -> String {
        value.formatted(.currency(code: "USD").precision(.fractionLength(2)))
    }

    /// "+4.70" or "−1.21"
    static func change(_ value: Double) -> String {
        sign(value) + abs(value).formatted(.number.precision(.fractionLength(2)))
    }

    /// "+3.42%" or "−1.21%". Takes percent units (3.42 means 3.42%).
    static func percent(_ value: Double, fractionDigits: Int = 2) -> String {
        sign(value) + abs(value).formatted(.number.precision(.fractionLength(fractionDigits))) + "%"
    }

    /// "3.4%" with no sign.
    static func unsignedPercent(_ value: Double, fractionDigits: Int = 1) -> String {
        value.formatted(.number.precision(.fractionLength(fractionDigits))) + "%"
    }

    /// "5%" or "2.5%", without trailing zeros.
    static func shortPercent(_ value: Double) -> String {
        value.formatted(.number.precision(.fractionLength(0...2))) + "%"
    }

    /// "214.6M"
    static func volume(_ value: Int) -> String {
        Double(value).formatted(.number.notation(.compactName).precision(.fractionLength(1)))
    }

    private static func sign(_ value: Double) -> String {
        value < 0 ? "\u{2212}" : "+"
    }
}

nonisolated extension AlertCondition {
    /// Short description of an alert, as "above $145.00" or "±3% move".
    func summary(value: Double) -> String {
        switch self {
        case .above: String(localized: "above \(PriceFormat.price(value))")
        case .below: String(localized: "below \(PriceFormat.price(value))")
        case .percentMove: String(localized: "±\(PriceFormat.unsignedPercent(value)) move")
        case .percentRise: String(localized: "up \(PriceFormat.unsignedPercent(value))")
        case .percentDrop: String(localized: "down \(PriceFormat.unsignedPercent(value))")
        }
    }

    /// The condition as a phrase, as "Drops 5%" or "Goes above $145.00".
    func phrase(value: Double) -> String {
        switch self {
        case .above: String(localized: "Goes above \(PriceFormat.price(value))")
        case .below: String(localized: "Goes below \(PriceFormat.price(value))")
        case .percentMove: String(localized: "Moves \(PriceFormat.shortPercent(value)) up or down")
        case .percentRise: String(localized: "Rises \(PriceFormat.shortPercent(value))")
        case .percentDrop: String(localized: "Drops \(PriceFormat.shortPercent(value))")
        }
    }
}

nonisolated extension PriceAlert {
    /// The day the alert ends in Eastern time, as "Feb 23", or nil if it has no end.
    var endDayText: String? { activeUntil.map(MarketCalendar().shortDay) }
}

nonisolated extension AlertRepeat {
    /// Label for the repeat options.
    var optionLabel: String {
        switch self {
        case .once: String(localized: "Once, then turn off")
        case .oncePerDay: String(localized: "Once per trading day")
        case .everyCrossing: String(localized: "Every time it crosses")
        }
    }

    /// Short label for alert rows.
    var shortLabel: String {
        switch self {
        case .once: String(localized: "Once")
        case .oncePerDay: String(localized: "Once per day")
        case .everyCrossing: String(localized: "Every crossing")
        }
    }
}

nonisolated extension AlertEvent {
    /// Headline for the Activity feed, as "NVDA crossed $140.00".
    var title: String {
        switch condition {
        case .above:
            String(localized: "\(symbol) crossed \(PriceFormat.price(threshold))")
        case .below:
            String(localized: "\(symbol) fell below \(PriceFormat.price(threshold))")
        case .percentMove, .percentRise, .percentDrop:
            String(localized: "\(symbol) moved \(PriceFormat.percent(movePercent ?? 0, fractionDigits: 1))")
        }
    }

    /// Detail line for the Activity feed.
    var subtitle: String {
        switch condition {
        case .above:
            String(localized: "Price above · hit \(PriceFormat.price(triggerPrice))")
        case .below:
            String(localized: "Price below · hit \(PriceFormat.price(triggerPrice))")
        case .percentMove, .percentRise, .percentDrop:
            String(localized: "% move · from \(PriceFormat.price(referencePrice ?? 0)) close")
        }
    }
}
