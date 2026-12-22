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

    struct Registration: Equatable {
        let name: String
        let email: String
        let password: String
    }

    private(set) var receivedRegistrations: [Registration] = []
    private(set) var signOutCount = 0

    func signUp(name: String, email: String, password: String) async throws(AuthError) -> UserSession {
        receivedRegistrations.append(Registration(name: name, email: email, password: password))
        return try result.get()
    }

    func signOut() async {
        signOutCount += 1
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
