import SwiftUI

/// The signed-in app: Watchlist, Alerts, Activity and Settings tabs.
/// Tabs become a sidebar on iPad; each tab uses a split view on iPad and a stack on iPhone.
struct MainView: View {
    @Bindable var viewModel: MainViewModel

    var body: some View {
        TabView(selection: $viewModel.selectedTab) {
            Tab("Watchlist", systemImage: "chart.line.uptrend.xyaxis", value: MainViewModel.Tab.watchlist) {
                AdaptiveNavigation(router: viewModel.watchlistRouter, placeholder: "Pick a stock") {
                    DashboardView(registry: viewModel.registry, onAddTicker: viewModel.showAddTicker)
                } destination: { destination($0) }
            }
            Tab("Alerts", systemImage: "bell", value: MainViewModel.Tab.alerts) {
                AdaptiveNavigation(router: viewModel.alertsRouter, placeholder: "Pick an alert") {
                    AlertsView(viewModel: viewModel.alerts)
                } destination: { destination($0) }
            }
            Tab("Activity", systemImage: "clock.arrow.circlepath", value: MainViewModel.Tab.activity) {
                AdaptiveNavigation(router: viewModel.activityRouter, placeholder: "Pick an event") {
                    ActivityView(viewModel: viewModel.activity)
                } destination: { destination($0) }
            }
            .badge(viewModel.unreadCount)
            Tab("Settings", systemImage: "gearshape", value: MainViewModel.Tab.settings) {
                NavigationStack {
                    SettingsView(viewModel: viewModel.settings)
                }
            }
        }
        .tabViewStyle(.sidebarAdaptable)
        .tint(DesignTokens.Colors.accent)
        .onChange(of: viewModel.selectedTab) { viewModel.refresh() }
        .onChange(of: viewModel.watchlistRouter.path) { viewModel.refresh() }
        .sheet(item: $viewModel.search, onDismiss: viewModel.searchDismissed) { search in
            SearchView(viewModel: search)
        }
    }

    @ViewBuilder
    private func destination(_ route: AppRoute) -> some View {
        switch route {
        case .stock(let symbol):
            StockDetailView(viewModel: viewModel.makeStockDetail(symbol: symbol))
        }
    }
}

extension SearchViewModel: Identifiable {
    nonisolated var id: ObjectIdentifier { ObjectIdentifier(self) }
}

#if DEBUG
@MainActor
private func previewMain() -> MainView {
    MainView(viewModel: MainViewModel(
        session: .preview,
        dependencies: AppDependencies(
            authService: PreviewAuthService(),
            store: PreviewData.store(),
            marketData: SampleMarketDataService(),
            alertInterpreter: PreviewAlertInterpreter(),
            notifications: PreviewNotificationService()
        ),
        onSignOut: {}
    ))
}

#Preview("Light") { previewMain() }
#Preview("Dark") { previewMain().preferredColorScheme(.dark) }
#Preview("Large text") { previewMain().dynamicTypeSize(.accessibility3) }
#endif
