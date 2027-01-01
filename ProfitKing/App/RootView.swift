import SwiftUI

/// Shows Log in, Sign up, Onboarding or the main app, as `AppViewModel.phase` says.
struct RootView: View {
    @State private var viewModel: AppViewModel

    /// - Parameter viewModel: App-level state.
    init(viewModel: AppViewModel) {
        _viewModel = State(initialValue: viewModel)
    }

    var body: some View {
        Group {
            switch viewModel.phase {
            case .main:
                if let main = viewModel.main {
                    MainView(viewModel: main)
                }
            case .onboarding:
                if let onboarding = viewModel.onboarding {
                    OnboardingView(viewModel: onboarding)
                }
            case .signup:
                if let signup = viewModel.signup {
                    SignupView(viewModel: signup)
                }
            case .login:
                LoginView(viewModel: viewModel.makeLoginViewModel())
            }
        }
        .animation(.default, value: viewModel.phase)
        .alert(
            "Not built yet",
            isPresented: $viewModel.isShowingUnbuiltNotice,
            presenting: viewModel.unbuiltScreen
        ) { _ in
            Button("OK", role: .cancel) {}
        } message: { screen in
            Text("\(screen.title) comes in a later step.")
        }
    }
}

#if DEBUG
@MainActor
private func previewRoot() -> RootView {
    RootView(viewModel: AppViewModel(dependencies: AppDependencies(
        authService: PreviewAuthService(),
        store: PreviewData.store(),
        marketData: SampleMarketDataService(),
        alertInterpreter: PreviewAlertInterpreter(),
        notifications: PreviewNotificationService()
    )))
}

#Preview("Light") { previewRoot() }
#Preview("Dark") { previewRoot().preferredColorScheme(.dark) }
#Preview("Large text") { previewRoot().dynamicTypeSize(.accessibility3) }
#endif
