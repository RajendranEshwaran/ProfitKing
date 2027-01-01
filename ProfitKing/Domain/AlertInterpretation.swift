import Foundation

/// What the user asked for in a sentence like "Tell me if NVDA drops 5% before earnings".
nonisolated struct AlertInterpretation: Equatable, Sendable {
    /// A ticker, or sometimes a company name. Not checked against real stocks yet.
    var stock: String
    var condition: AlertCondition
    /// Target price in dollars, or move size in percent, depending on `condition`.
    var value: Double
    /// Nil when the sentence doesn't say how often.
    var repeatRule: AlertRepeat?
    /// The alert should stop at the stock's next earnings report.
    var endsAtEarnings: Bool
}
