import Foundation

/// A stand-in `AuthService` used until the real backend exists.
///
/// It accepts any email and password, after a short delay, so the rest of the app
/// can be built and tried. Face ID, Apple and Google report `providerUnavailable`.
///
/// - Important: Not for release. It is replaced by the real service with the planned
///   security work (Keychain-backed sessions, biometric unlock, secure transport).
actor DevelopmentAuthService: AuthService {
    private let delay: Duration

    /// - Parameter delay: Simulated network latency.
    init(delay: Duration = .milliseconds(600)) {
        self.delay = delay
    }

    func signIn(email: String, password: String) async throws(AuthError) -> UserSession {
        do {
            try await Task.sleep(for: delay)
        } catch {
            throw .cancelled
        }
        return UserSession(userID: "dev-\(email.lowercased())", email: email)
    }

    func signIn(with provider: AuthProvider) async throws(AuthError) -> UserSession {
        throw .providerUnavailable(provider)
    }

    func signUp(name: String, email: String, password: String) async throws(AuthError) -> UserSession {
        try await signIn(email: email, password: password)
    }

    func signOut() async {}
}
