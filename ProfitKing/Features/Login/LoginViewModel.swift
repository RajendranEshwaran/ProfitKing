import Foundation
import Observation

/// What the Log in screen asks its owner to do next.
enum LoginEvent: Equatable {
    case signedIn(UserSession)
    case createAccount
    case forgotPassword
}

/// State and actions for the Log in screen.
@Observable
@MainActor
final class LoginViewModel {
    /// The sign-in currently running, so only its button shows a spinner.
    enum PendingAction: Equatable {
        case password
        case provider(AuthProvider)
    }

    var email = "" {
        didSet { errorMessage = nil }
    }

    var password = "" {
        didSet { errorMessage = nil }
    }

    private(set) var pendingAction: PendingAction?
    /// A message for the last failed sign-in. Editing either field clears it.
    private(set) var errorMessage: String?

    /// True while any sign-in is running.
    var isBusy: Bool { pendingAction != nil }

    /// True when the email looks valid, a password is entered and nothing is running.
    var canSubmit: Bool {
        Self.isValidEmail(trimmedEmail) && !password.isEmpty && !isBusy
    }

    private var trimmedEmail: String {
        email.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    private let authService: any AuthService
    private let onEvent: (LoginEvent) -> Void

    /// - Parameters:
    ///   - authService: Performs the sign-in.
    ///   - onEvent: Receives sign-in success and navigation requests.
    init(authService: any AuthService, onEvent: @escaping (LoginEvent) -> Void) {
        self.authService = authService
        self.onEvent = onEvent
    }

    /// Signs in with the entered email and password. Does nothing unless `canSubmit` is true.
    func signIn() async {
        guard canSubmit else { return }
        pendingAction = .password
        defer { pendingAction = nil }
        do {
            let session = try await authService.signIn(email: trimmedEmail, password: password)
            onEvent(.signedIn(session))
        } catch {
            errorMessage = Self.message(for: error)
        }
    }

    /// Signs in with Face ID, Apple or Google. Does nothing while another sign-in runs.
    func signIn(with provider: AuthProvider) async {
        guard !isBusy else { return }
        pendingAction = .provider(provider)
        defer { pendingAction = nil }
        do {
            let session = try await authService.signIn(with: provider)
            onEvent(.signedIn(session))
        } catch {
            errorMessage = Self.message(for: error)
        }
    }

    func createAccountTapped() {
        onEvent(.createAccount)
    }

    func forgotPasswordTapped() {
        onEvent(.forgotPassword)
    }

    private static func isValidEmail(_ candidate: String) -> Bool {
        candidate.wholeMatch(of: /[^@\s]+@[^@\s]+\.[^@\s]+/) != nil
    }

    private static func message(for error: AuthError) -> String? {
        switch error {
        case .invalidCredentials:
            String(localized: "That email and password don't match. Try again.")
        case .networkUnavailable:
            String(localized: "Can't reach the server. Check your connection and try again.")
        case .providerUnavailable(let provider):
            String(localized: "Signing in with \(provider.displayName) isn't available yet.")
        case .cancelled:
            nil
        case .unknown:
            String(localized: "Something went wrong. Try again.")
        }
    }
}
