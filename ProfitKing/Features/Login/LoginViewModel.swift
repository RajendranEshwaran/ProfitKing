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
        EmailAddress.isValid(trimmedEmail) && !password.isEmpty && !isBusy
    }

    private var trimmedEmail: String {
        EmailAddress.trimmed(email)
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
            errorMessage = error.userMessage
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
            errorMessage = error.userMessage
        }
    }

    func createAccountTapped() {
        onEvent(.createAccount)
    }

    func forgotPasswordTapped() {
        onEvent(.forgotPassword)
    }
}
