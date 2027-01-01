import Foundation

extension AlertInterpreterError {
    /// A sentence to show the user.
    var userMessage: String {
        switch self {
        case .notUnderstood:
            String(localized: "I need a stock and a price or percent, like “Tell me if NVDA drops 5%”.")
        case .unsupported(.dollarMove):
            String(localized: "Use a percent or a target price, like “drops 5%” or “falls below $120”.")
        case .unsupported(.reference):
            String(localized: "Percent moves are measured from the previous close only.")
        case .unsupported(.endDate):
            String(localized: "An alert can end at the next earnings report, but not on another date yet.")
        case .unsupported(.direction):
            String(localized: "Say whether the price should go above or below that.")
        case .failed:
            String(localized: "Couldn't read that just now. Try again.")
        }
    }
}
