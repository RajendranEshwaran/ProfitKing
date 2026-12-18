import SwiftUI

/// Shows Log in until someone signs in, then the main app.
struct RootView: View {
    @State private var viewModel: AppViewModel

    /// - Parameter viewModel: App-level state.
    init(viewModel: AppViewModel) {
        _viewModel = State(initialValue: viewModel)
    }

    var body: some View {
        Group {
            if viewModel.session != nil {
                // Template screen; replaced when the Watchlist is built.
                ContentView()
            } else {
                LoginView(viewModel: viewModel.makeLoginViewModel())
            }
        }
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
#Preview("Light") { RootView(viewModel: AppViewModel(authService: PreviewAuthService())) }
#Preview("Dark") {
    RootView(viewModel: AppViewModel(authService: PreviewAuthService()))
        .preferredColorScheme(.dark)
}
#endif
