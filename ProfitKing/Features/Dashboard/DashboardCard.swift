import SwiftUI

/// Stable identifier of a kind of dashboard card. Saved in the layout, so never rename one.
struct DashboardCardID: Hashable, Sendable, RawRepresentable {
    let rawValue: String

    init(rawValue: String) {
        self.rawValue = rawValue
    }

    static let marketStatus = DashboardCardID(rawValue: "marketStatus")
    static let nearTrigger = DashboardCardID(rawValue: "nearTrigger")
    static let myStocks = DashboardCardID(rawValue: "myStocks")
}

/// A feature shown on the dashboard. Each card has its own ViewModel and view.
/// Register cards with `CardRegistry`; the dashboard renders whatever it holds.
@MainActor
protocol DashboardCard {
    associatedtype ViewModel: AnyObject
    associatedtype Body: View

    var id: DashboardCardID { get }
    /// Name shown in Customize dashboard.
    var title: String { get }
    /// SF Symbol shown in Customize dashboard.
    var systemImage: String { get }
    var viewModel: ViewModel { get }

    /// The card's view, bound to `viewModel`.
    @ViewBuilder func makeView() -> Body
}

/// A type-erased `DashboardCard`, so cards of different types can share one list.
struct AnyDashboardCard: Identifiable {
    let id: DashboardCardID
    let title: String
    let systemImage: String
    private let build: @MainActor () -> AnyView

    init(_ card: some DashboardCard) {
        id = card.id
        title = card.title
        systemImage = card.systemImage
        build = { AnyView(card.makeView()) }
    }

    @MainActor
    func makeView() -> AnyView {
        build()
    }
}
