import Foundation
import Observation

/// App-level state: who is signed in, and which top-level screen shows.
@Observable
@MainActor
final class AppViewModel {
    /// The top-level screen.
    enum Phase: Equatable {
        case login
        case signup
        case onboarding
        case main
    }

    /// Screens a link can ask for that don't exist yet.
    enum UnbuiltScreen: Equatable {
        case forgotPassword

        var title: String {
            switch self {
            case .forgotPassword: String(localized: "Password reset")
            }
        }
    }

    private(set) var phase: Phase = .login
    private(set) var session: UserSession?
    private(set) var unbuiltScreen: UnbuiltScreen?
    private(set) var signup: SignupViewModel?
    private(set) var onboarding: OnboardingViewModel?
    private(set) var main: MainViewModel?

    /// Drives the "not built yet" alert.
    var isShowingUnbuiltNotice: Bool {
        get { unbuiltScreen != nil }
        set { if !newValue { unbuiltScreen = nil } }
    }

    private let dependencies: AppDependencies

    /// - Parameter dependencies: Services shared by every screen.
    init(dependencies: AppDependencies) {
        self.dependencies = dependencies
    }

    /// Builds the Log in screen's ViewModel, wired back to this object.
    func makeLoginViewModel() -> LoginViewModel {
        LoginViewModel(authService: dependencies.authService) { [weak self] event in
            self?.handle(event)
        }
    }

    func handle(_ event: LoginEvent) {
        switch event {
        case .signedIn(let session):
            enterApp(as: session)
        case .createAccount:
            signup = SignupViewModel(authService: dependencies.authService) { [weak self] event in
                self?.handle(event)
            }
            phase = .signup
        case .forgotPassword:
            unbuiltScreen = .forgotPassword
        }
    }

    func handle(_ event: SignupEvent) {
        switch event {
        case .signedUp(let session):
            enterApp(as: session)
        case .showLogin:
            signup = nil
            phase = .login
        }
    }

    /// Logs out: stops alert checking and returns to Log in.
    func signOut() {
        main?.stop()
        main = nil
        onboarding = nil
        signup = nil
        session = nil
        phase = .login
    }

    private func enterApp(as session: UserSession) {
        self.session = session
        signup = nil
        let onboarded = (try? dependencies.store.preferences().hasCompletedOnboarding) ?? false
        if onboarded {
            startMain()
        } else {
            onboarding = OnboardingViewModel(
                notifications: dependencies.notifications,
                preferencesStore: dependencies.store
            ) { [weak self] in
                self?.startMain()
            }
            phase = .onboarding
        }
    }

    private func startMain() {
        guard let session else { return }
        onboarding = nil
        let main = MainViewModel(session: session, dependencies: dependencies) { [weak self] in
            self?.signOut()
        }
        main.start()
        self.main = main
        phase = .main
    }
}
