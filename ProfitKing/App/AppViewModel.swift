import Foundation
import Observation

/// App-level state: who is signed in, and which screen to show.
@Observable
@MainActor
final class AppViewModel {
    /// Screens a link can ask for that don't exist yet.
    enum UnbuiltScreen: Equatable {
        case signUp
        case forgotPassword

        var title: String {
            switch self {
            case .signUp: String(localized: "Sign up")
            case .forgotPassword: String(localized: "Password reset")
            }
        }
    }

    private(set) var session: UserSession?
    private(set) var unbuiltScreen: UnbuiltScreen?

    /// Drives the "not built yet" alert.
    var isShowingUnbuiltNotice: Bool {
        get { unbuiltScreen != nil }
        set { if !newValue { unbuiltScreen = nil } }
    }

    private let authService: any AuthService

    /// - Parameter authService: Shared by every screen that signs people in.
    init(authService: any AuthService) {
        self.authService = authService
    }

    /// Builds the Log in screen's ViewModel, wired back to this object.
    func makeLoginViewModel() -> LoginViewModel {
        LoginViewModel(authService: authService) { [weak self] event in
            self?.handle(event)
        }
    }

    func handle(_ event: LoginEvent) {
        switch event {
        case .signedIn(let session):
            self.session = session
        case .createAccount:
            unbuiltScreen = .signUp
        case .forgotPassword:
            unbuiltScreen = .forgotPassword
        }
    }
}
