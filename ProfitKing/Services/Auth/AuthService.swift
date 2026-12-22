import Foundation

/// A signed-in user.
nonisolated struct UserSession: Equatable, Sendable {
    let userID: String
    let email: String
}

/// Third-party and device sign-in methods offered on the Log in screen.
nonisolated enum AuthProvider: String, CaseIterable, Sendable {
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
nonisolated enum AuthError: Error, Equatable, Sendable {
    case invalidCredentials
    case networkUnavailable
    /// The method isn't available yet, or isn't set up on this device.
    case providerUnavailable(AuthProvider)
    /// Sign-up: an account already uses this email.
    case emailInUse
    case cancelled
    case unknown
}

/// Signs people in and out. Implementations that talk to a server must be actors.
protocol AuthService: Sendable {
    /// Signs in with an email address and password.
    func signIn(email: String, password: String) async throws(AuthError) -> UserSession

    /// Signs in with Face ID, Apple or Google.
    func signIn(with provider: AuthProvider) async throws(AuthError) -> UserSession

    /// Creates an account and signs in to it.
    func signUp(name: String, email: String, password: String) async throws(AuthError) -> UserSession

    /// Ends the session on the server, if there is one.
    func signOut() async
}
