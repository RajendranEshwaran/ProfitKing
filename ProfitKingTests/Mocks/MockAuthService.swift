@testable import ProfitKing

/// An `AuthService` that returns a scripted result and records how it was called.
actor MockAuthService: AuthService {
    struct Credentials: Equatable {
        let email: String
        let password: String
    }

    private let result: Result<UserSession, AuthError>
    private(set) var receivedCredentials: [Credentials] = []
    private(set) var receivedProviders: [AuthProvider] = []

    init(result: Result<UserSession, AuthError>) {
        self.result = result
    }

    func signIn(email: String, password: String) async throws(AuthError) -> UserSession {
        receivedCredentials.append(Credentials(email: email, password: password))
        return try result.get()
    }

    func signIn(with provider: AuthProvider) async throws(AuthError) -> UserSession {
        receivedProviders.append(provider)
        return try result.get()
    }
}

/// Collects the events a ViewModel sends to its owner.
@MainActor
final class EventRecorder<Event> {
    private(set) var events: [Event] = []

    func record(_ event: Event) {
        events.append(event)
    }
}
