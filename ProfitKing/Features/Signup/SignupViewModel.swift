import Foundation
import Observation

/// What Sign up asks the app to do.
enum SignupEvent: Equatable {
    case signedUp(UserSession)
    case showLogin
}

/// State for Sign up: name, email, password strength, terms, and the create-account call.
@Observable
@MainActor
final class SignupViewModel {
    var name = "" { didSet { errorMessage = nil } }
    var email = "" { didSet { errorMessage = nil } }
    var password = "" { didSet { errorMessage = nil } }
    /// Starts unchecked: agreeing must be the user's own action.
    var agreedToTerms = false
    private(set) var pending: PendingAction?
    private(set) var errorMessage: String?

    enum PendingAction: Equatable {
        case email
        case apple
    }

    private let authService: any AuthService
    private let onEvent: (SignupEvent) -> Void

    init(authService: any AuthService, onEvent: @escaping (SignupEvent) -> Void) {
        self.authService = authService
        self.onEvent = onEvent
    }

    var trimmedName: String { name.trimmingCharacters(in: .whitespacesAndNewlines) }
    var trimmedEmail: String { EmailAddress.trimmed(email) }
    var strength: PasswordStrength { PasswordStrength.evaluate(password) }
    var isBusy: Bool { pending != nil }

    var canSubmit: Bool {
        !trimmedName.isEmpty
            && EmailAddress.isValid(trimmedEmail)
            && strength.isAcceptable
            && agreedToTerms
            && !isBusy
    }

    /// Why Create account is disabled, for VoiceOver and the hint under the button.
    var submitHint: String? {
        if trimmedName.isEmpty { return String(localized: "Enter your name.") }
        if !EmailAddress.isValid(trimmedEmail) { return String(localized: "Enter a valid email.") }
        if !strength.isAcceptable { return String(localized: "Choose a stronger password.") }
        if !agreedToTerms { return String(localized: "Agree to the terms to continue.") }
        return nil
    }

    func createAccount() async {
        guard canSubmit else { return }
        pending = .email
        defer { pending = nil }
        do {
            let session = try await authService.signUp(name: trimmedName, email: trimmedEmail, password: password)
            onEvent(.signedUp(session))
        } catch {
            errorMessage = error.userMessage
        }
    }

    func signUpWithApple() async {
        guard !isBusy else { return }
        pending = .apple
        defer { pending = nil }
        do {
            let session = try await authService.signIn(with: .apple)
            onEvent(.signedUp(session))
        } catch {
            errorMessage = error.userMessage
        }
    }

    func showLogin() {
        onEvent(.showLogin)
    }
}
