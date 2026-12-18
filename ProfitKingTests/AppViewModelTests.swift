import Testing
@testable import ProfitKing

@MainActor
struct AppViewModelTests {
    private let session = UserSession(userID: "u1", email: "ada@example.com")

    @Test func startsSignedOut() {
        let app = AppViewModel(authService: MockAuthService(result: .success(session)))
        #expect(app.session == nil)
        #expect(!app.isShowingUnbuiltNotice)
    }

    @Test func signingInThroughLoginStoresTheSession() async {
        let app = AppViewModel(authService: MockAuthService(result: .success(session)))
        let login = app.makeLoginViewModel()
        login.email = "ada@example.com"
        login.password = "secret"

        await login.signIn()

        #expect(app.session == session)
    }

    @Test func unbuiltScreensShowANoticeThatCanBeDismissed() {
        let app = AppViewModel(authService: MockAuthService(result: .success(session)))

        app.handle(.createAccount)
        #expect(app.unbuiltScreen == .signUp)
        #expect(app.isShowingUnbuiltNotice)

        app.isShowingUnbuiltNotice = false
        #expect(app.unbuiltScreen == nil)

        app.handle(.forgotPassword)
        #expect(app.unbuiltScreen == .forgotPassword)
    }
}
