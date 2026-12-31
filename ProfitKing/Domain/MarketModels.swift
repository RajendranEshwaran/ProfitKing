import Foundation

/// A stock's latest price and today's trading figures.
nonisolated struct Quote: Equatable, Sendable, Identifiable {
    var id: String { symbol }

    let symbol: String
    let name: String
    let exchange: String
    let price: Double
    let previousClose: Double
    let open: Double
    let high: Double
    let low: Double
    /// Shares traded today. Nil when the provider doesn't report it (Finnhub's free quote doesn't).
    let volume: Int?
    let fiftyTwoWeekHigh: Double
    let updatedAt: Date

    /// Change from the previous close, in dollars.
    var change: Double { price - previousClose }

    /// Change from the previous close, in percent (3.42 means +3.42%).
    var changePercent: Double {
        previousClose == 0 ? 0 : change / previousClose * 100
    }

    var isUp: Bool { change >= 0 }

    /// The quote after a live trade at `newPrice`, widening today's high and low if needed.
    func updating(price newPrice: Double, at date: Date) -> Quote {
        Quote(
            symbol: symbol,
            name: name,
            exchange: exchange,
            price: newPrice,
            previousClose: previousClose,
            open: open,
            high: max(high, newPrice),
            low: min(low, newPrice),
            volume: volume,
            fiftyTwoWeekHigh: max(fiftyTwoWeekHigh, newPrice),
            updatedAt: date
        )
    }
}

/// One live trade price.
nonisolated struct PriceTick: Equatable, Sendable {
    let symbol: String
    let price: Double
    let date: Date
}

/// One point on a price chart.
nonisolated struct PricePoint: Equatable, Sendable, Identifiable {
    var id: Date { date }
    let date: Date
    let price: Double
}

/// The time span a price chart covers.
nonisolated enum ChartRange: String, CaseIterable, Sendable, Identifiable {
    case day = "1D"
    case week = "1W"
    case month = "1M"
    case threeMonths = "3M"
    case year = "1Y"

    var id: String { rawValue }

    /// Short label for the range picker.
    var label: String { rawValue }
}

/// A search result for a ticker symbol or company name.
nonisolated struct SymbolMatch: Equatable, Sendable, Identifiable {
    var id: String { symbol }
    let symbol: String
    let name: String
    let exchange: String
}

/// Whether the US market is open, and when that next changes.
nonisolated struct MarketStatus: Equatable, Sendable {
    let isOpen: Bool
    let nextChange: Date
}

/// A stock the user follows.
nonisolated struct WatchlistEntry: Equatable, Sendable, Identifiable {
    var id: String { symbol }
    let symbol: String
    let name: String
    let exchange: String
    let addedAt: Date
}
