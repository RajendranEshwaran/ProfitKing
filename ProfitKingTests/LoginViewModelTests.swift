import Testing
@testable import ProfitKing

@MainActor
struct LoginViewModelTests {
    private let session = UserSession(userID: "u1", email: "ada@example.com")

    private func makeSUT(
        result: Result<UserSession, AuthError>? = nil
    ) -> (LoginViewModel, MockAuthService, EventRecorder<LoginEvent>) {
        let service = MockAuthService(result: result ?? .success(session))
        let recorder = EventRecorder<LoginEvent>()
        let viewModel = LoginViewModel(authService: service) { recorder.record($0) }
        return (viewModel, service, recorder)
    }

    // MARK: Validation

    @Test func cannotSubmitUntilEmailAndPasswordAreEntered() {
        let (viewModel, _, _) = makeSUT()
        #expect(!viewModel.canSubmit)

        viewModel.email = "ada@example.com"
        #expect(!viewModel.canSubmit)

        viewModel.password = "secret"
        #expect(viewModel.canSubmit)
    }

    @Test(arguments: ["ada", "ada@", "ada@example", "a da@example.com", "@example.com"])
    func rejectsMalformedEmail(_ email: String) {
        let (viewModel, _, _) = makeSUT()
        viewModel.email = email
        viewModel.password = "secret"
        #expect(!viewModel.canSubmit)
    }

    // MARK: Email and password

    @Test func successfulSignInTrimsEmailAndReportsSession() async {
        let (viewModel, service, recorder) = makeSUT()
        viewModel.email = "  ada@example.com \n"
        viewModel.password = "secret"

        await viewModel.signIn()

        #expect(await service.receivedCredentials == [.init(email: "ada@example.com", password: "secret")])
        #expect(recorder.events == [.signedIn(session)])
        #expect(viewModel.errorMessage == nil)
        #expect(viewModel.pendingAction == nil)
    }

    @Test func failedSignInShowsMessageAndReportsNothing() async {
        let (viewModel, _, recorder) = makeSUT(result: .failure(.invalidCredentials))
        viewModel.email = "ada@example.com"
        viewModel.password = "wrong"

        await viewModel.signIn()

        #expect(viewModel.errorMessage != nil)
        #expect(recorder.events.isEmpty)
        #expect(viewModel.pendingAction == nil)
    }

    @Test func cancelledSignInShowsNoMessage() async {
        let (viewModel, _, _) = makeSUT(result: .failure(.cancelled))
        viewModel.email = "ada@example.com"
        viewModel.password = "secret"

        await viewModel.signIn()

        #expect(viewModel.errorMessage == nil)
    }

    @Test func editingEitherFieldClearsTheError() async {
        let (viewModel, _, _) = makeSUT(result: .failure(.networkUnavailable))
        viewModel.email = "ada@example.com"
        viewModel.password = "secret"

        await viewModel.signIn()
        #expect(viewModel.errorMessage != nil)
        viewModel.password = "secret2"
        #expect(viewModel.errorMessage == nil)

        await viewModel.signIn()
        #expect(viewModel.errorMessage != nil)
        viewModel.email = "ada@example.org"
        #expect(viewModel.errorMessage == nil)
    }

    @Test func signInIsIgnoredWhenFormIsIncomplete() async {
        let (viewModel, service, recorder) = makeSUT()
        viewModel.email = "ada@example.com"

        await viewModel.signIn()

        #expect(await service.receivedCredentials.isEmpty)
        #expect(recorder.events.isEmpty)
    }

    // MARK: Providers

    @Test(arguments: AuthProvider.allCases)
    func providerSignInReportsSession(_ provider: AuthProvider) async {
        let (viewModel, service, recorder) = makeSUT()

        await viewModel.signIn(with: provider)

        #expect(await service.receivedProviders == [provider])
        #expect(recorder.events == [.signedIn(session)])
    }

    @Test func unavailableProviderShowsMessage() async {
        let (viewModel, _, recorder) = makeSUT(result: .failure(.providerUnavailable(.google)))

        await viewModel.signIn(with: .google)

        #expect(viewModel.errorMessage?.contains("Google") == true)
        #expect(recorder.events.isEmpty)
    }

    // MARK: Navigation

    @Test func linksReportNavigationEvents() {
        let (viewModel, _, recorder) = makeSUT()

        viewModel.forgotPasswordTapped()
        viewModel.createAccountTapped()

        #expect(recorder.events == [.forgotPassword, .createAccount])
    }
}
