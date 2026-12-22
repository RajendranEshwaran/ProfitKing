import Foundation

extension AuthError {
    /// What to tell the user, or nil when there's nothing to say (they cancelled).
    var userMessage: String? {
        switch self {
        case .invalidCredentials:
            String(localized: "That email and password don't match. Try again.")
        case .networkUnavailable:
            String(localized: "Can't reach the server. Check your connection and try again.")
        case .providerUnavailable(let provider):
            String(localized: "Signing in with \(provider.displayName) isn't available yet.")
        case .emailInUse:
            String(localized: "An account already uses that email. Log in instead.")
        case .cancelled:
            nil
        case .unknown:
            String(localized: "Something went wrong. Try again.")
        }
    }
}
