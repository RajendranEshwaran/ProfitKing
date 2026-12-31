import Foundation

extension MarketDataError {
    /// A sentence to show the user.
    var userMessage: String {
        switch self {
        case .unknownSymbol(let symbol):
            String(localized: "No match for \(symbol).")
        case .networkUnavailable:
            String(localized: "You're offline. Check your connection and try again.")
        case .missingAPIKey(let provider):
            String(localized: "\(provider.displayName) data isn't set up in this version of the app.")
        case .invalidAPIKey(let provider):
            String(localized: "\(provider.displayName) didn't accept the app's API key.")
        case .rateLimited(let provider):
            String(localized: "\(provider.displayName) is limiting requests. Try again in a minute.")
        case .notIncludedInPlan(let provider):
            String(localized: "The app's \(provider.displayName) plan doesn't include this data.")
        case .badResponse:
            String(localized: "The market data server sent something unexpected. Try again.")
        }
    }
}
