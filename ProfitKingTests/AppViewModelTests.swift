import Testing
@testable import ProfitKing

@MainActor
struct AppViewModelTests {
    private let session = UserSession(userID: "u1", email: "ada@example.com")

    private func makeSUT(onboarded: Bool = false) throws -> (AppViewModel, SwiftDataStore) {
        let store = try SwiftDataStore.inMemory()
        if onboarded {
            var preferences = try store.preferences()
            preferences.hasCompletedOnboarding = true
            try store.savePreferences(preferences)
        }
        let app = AppViewModel(dependencies: AppDependencies(
            authService: MockAuthService(result: .success(session)),
            store: store,
            marketData: MockMarketDataService(),
            alertInterpreter: MockAlertInterpreter(),
            notifications: MockNotificationService()
        ))
        return (app, store)
    }

    @Test func startsSignedOutOnLogin() throws {
        let (app, _) = try makeSUT()
        #expect(app.session == nil)
        #expect(app.phase == .login)
        #expect(!app.isShowingUnbuiltNotice)
    }

    @Test func firstSignInGoesToOnboardingThenMain() async throws {
        let (app, store) = try makeSUT()
        let login = app.makeLoginViewModel()
        login.email = "ada@example.com"
        login.password = "secret"

        await login.signIn()

        #expect(app.session == session)
        #expect(app.phase == .onboarding)

        app.onboarding?.notNow()

        #expect(app.phase == .main)
        #expect(app.main != nil)
        #expect(try store.preferences().hasCompletedOnboarding)
    }

    @Test func returningUserSkipsOnboarding() throws {
        let (app, _) = try makeSUT(onboarded: true)

        app.handle(LoginEvent.signedIn(session))

        #expect(app.phase == .main)
    }

    @Test func createAccountShowsSignupAndBack() throws {
        let (app, _) = try makeSUT()

        app.handle(LoginEvent.createAccount)
        #expect(app.phase == .signup)
        #expect(app.signup != nil)

        app.handle(SignupEvent.showLogin)
        #expect(app.phase == .login)
        #expect(app.signup == nil)
    }

    @Test func signingUpEntersTheApp() throws {
        let (app, _) = try makeSUT()
        app.handle(LoginEvent.createAccount)

        app.handle(SignupEvent.signedUp(session))

        #expect(app.session == session)
        #expect(app.phase == .onboarding)
    }

    @Test func signOutReturnsToLogin() throws {
        let (app, _) = try makeSUT(onboarded: true)
        app.handle(LoginEvent.signedIn(session))

        app.signOut()

        #expect(app.phase == .login)
        #expect(app.session == nil)
        #expect(app.main == nil)
    }

    @Test func forgotPasswordShowsANoticeThatCanBeDismissed() throws {
        let (app, _) = try makeSUT()

        app.handle(LoginEvent.forgotPassword)
        #expect(app.unbuiltScreen == .forgotPassword)
        #expect(app.isShowingUnbuiltNotice)

        app.isShowingUnbuiltNotice = false
        #expect(app.unbuiltScreen == nil)
    }
}
