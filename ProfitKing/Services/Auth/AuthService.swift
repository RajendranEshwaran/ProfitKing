import Foundation

/// A signed-in user.
struct UserSession: Equatable, Sendable {
    let userID: String
    let email: String
}

/// Third-party and device sign-in methods offered on the Log in screen.
enum AuthProvider: String, CaseIterable, Sendable {
    case faceID
    case apple
    case google

    /// The name people see, as in "Face ID".
    var displayName: String {
        switch self {
        case .faceID: String(localized: "Face ID")
        case .apple: String(localized: "Apple")
        case .google: String(localized: "Google")
        }
    }
}

/// Why sign-in failed.
enum AuthError: Error, Equatable, Sendable {
    case invalidCredentials
    case networkUnavailable
    /// The method isn't available yet, or isn't set up on this device.
    case providerUnavailable(AuthProvider)
    case cancelled
    case unknown
}

/// Signs people in. Implementations that talk to a server must be actors.
protocol AuthService: Sendable {
    /// Signs in with an email address and password.
    func signIn(email: String, password: String) async throws(AuthError) -> UserSession

    /// Signs in with Face ID, Apple or Google.
    func signIn(with provider: AuthProvider) async throws(AuthError) -> UserSession
}
