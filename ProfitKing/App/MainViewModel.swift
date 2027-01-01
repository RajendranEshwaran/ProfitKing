import Foundation
import Observation

/// The signed-in app: tabs, their navigation, the dashboard registry, and the alert monitor.
/// Created on sign-in and thrown away on sign-out.
@Observable
@MainActor
final class MainViewModel {
    enum Tab: Hashable, CaseIterable {
        case watchlist
        case alerts
        case activity
        case settings
    }

    var selectedTab: Tab = .watchlist
    /// The Add ticker sheet, when shown.
    var search: SearchViewModel?

    let watchlistRouter = NavigationRouter()
    let alertsRouter = NavigationRouter()
    let activityRouter = NavigationRouter()
    let registry: CardRegistry
    let alerts: AlertsViewModel
    let activity: ActivityViewModel
    let settings: SettingsViewModel

    private let myStocks: MyStocksCardViewModel
    private let nearTrigger: NearTriggerCardViewModel
    private let dependencies: AppDependencies
    private let monitor: AlertMonitor

    /// - Parameters:
    ///   - session: Who is signed in.
    ///   - dependencies: Shared services.
    ///   - onSignOut: Called after the user logs out.
    init(session: UserSession, dependencies: AppDependencies, onSignOut: @escaping () -> Void) {
        self.dependencies = dependencies
        // Child ViewModels call back through this, since `self` isn't usable until init finishes.
        let owner = WeakOwner()
        let store = dependencies.store
        let market = dependencies.marketData
        registry = CardRegistry(layoutStore: store)
        monitor = AlertMonitor(
            marketData: market,
            alertStore: store,
            activityStore: store,
            preferencesStore: store,
            notifications: dependencies.notifications
        )

        myStocks = MyStocksCardViewModel(
            watchlistStore: store, alertStore: store, marketData: market,
            onSelect: { owner.main?.showStock($0, from: .watchlist) },
            onAdd: { owner.main?.showAddTicker() }
        )
        nearTrigger = NearTriggerCardViewModel(
            alertStore: store, marketData: market,
            onShowAlerts: { owner.main?.selectedTab = .alerts }
        )
        alerts = AlertsViewModel(
            alertStore: store, watchlistStore: store, marketData: market,
            interpreter: dependencies.alertInterpreter,
            onOpenStock: { owner.main?.showStock($0, from: .alerts) },
            onAddTicker: { owner.main?.showAddTicker() }
        )
        activity = ActivityViewModel(
            activityStore: store,
            onOpenStock: { owner.main?.showStock($0, from: .activity) }
        )
        settings = SettingsViewModel(
            preferencesStore: store, activityStore: store,
            notifications: dependencies.notifications, authService: dependencies.authService,
            marketData: market, accountEmail: session.email,
            onEvent: { event in
                switch event {
                case .signedOut: onSignOut()
                }
            }
        )

        registry.register(MarketStatusCard(viewModel: MarketStatusCardViewModel(marketData: market)))
        registry.register(NearTriggerCard(viewModel: nearTrigger))
        registry.register(MyStocksCard(viewModel: myStocks))
        owner.main = self
    }

    /// Unread Activity entries, for the tab badge.
    var unreadCount: Int { activity.unreadCount }

    /// Starts checking alerts against live prices.
    func start() {
        monitor.start()
        activity.load()
    }

    func stop() {
        monitor.stop()
    }

    /// Reloads screens that may show data changed elsewhere (a new ticker, an edited alert, a fired alert).
    func refresh() {
        myStocks.refresh()
        nearTrigger.refresh()
        alerts.refresh()
        activity.load()
    }

    func showAddTicker() {
        search = SearchViewModel(
            marketData: dependencies.marketData,
            watchlistStore: dependencies.store,
            preferencesStore: dependencies.store
        )
    }

    func searchDismissed() {
        search = nil
        refresh()
    }

    /// Opens Stock detail inside `tab`.
    func showStock(_ symbol: String, from tab: Tab) {
        selectedTab = tab
        router(for: tab)?.show(.stock(symbol: symbol))
    }

    func router(for tab: Tab) -> NavigationRouter? {
        switch tab {
        case .watchlist: watchlistRouter
        case .alerts: alertsRouter
        case .activity: activityRouter
        case .settings: nil
        }
    }

    func makeStockDetail(symbol: String) -> StockDetailViewModel {
        StockDetailViewModel(
            symbol: symbol,
            marketData: dependencies.marketData,
            watchlistStore: dependencies.store,
            alertStore: dependencies.store,
            onShowAllAlerts: { [weak self] in
                self?.alertsRouter.popToRoot()
                self?.selectedTab = .alerts
            }
        )
    }
}

/// Lets child ViewModels reach `MainViewModel` without keeping it alive.
@MainActor
private final class WeakOwner {
    weak var main: MainViewModel?
}
