#if DEBUG
import Foundation

/// An `AuthService` for SwiftUI Previews that returns a fixed result immediately.
struct PreviewAuthService: AuthService {
    var result: Result<UserSession, AuthError> = .success(.preview)

    func signIn(email: String, password: String) async throws(AuthError) -> UserSession {
        try result.get()
    }

    func signIn(with provider: AuthProvider) async throws(AuthError) -> UserSession {
        try result.get()
    }

    func signUp(name: String, email: String, password: String) async throws(AuthError) -> UserSession {
        try result.get()
    }

    func signOut() async {}
}

extension UserSession {
    /// A sample session for Previews.
    static let preview = UserSession(userID: "preview", email: "ada@example.com")
}
#endif
