import Foundation
import Observation

/// Screens that can be pushed inside a tab.
enum AppRoute: Hashable {
    case stock(symbol: String)
}

/// Navigation state for one tab. Pushes onto a stack on iPhone and replaces
/// the detail column of a split view on iPad.
@Observable
@MainActor
final class NavigationRouter {
    /// The pushed screens, on iPhone.
    var path: [AppRoute] = []
    /// The detail column's screen, on iPad.
    var detail: AppRoute?
    private(set) var usesSplitView = false

    /// Shows `route`: pushed on iPhone, in the detail column on iPad.
    func show(_ route: AppRoute) {
        if usesSplitView {
            detail = route
        } else if path.last != route {
            path.append(route)
        }
    }

    /// Goes back to the tab's first screen.
    func popToRoot() {
        path.removeAll()
        detail = nil
    }

    /// Switches layout, carrying the current screen across (for example, on iPad multitasking).
    func setUsesSplitView(_ split: Bool) {
        guard split != usesSplitView else { return }
        usesSplitView = split
        if split {
            detail = path.last
            path.removeAll()
        } else {
            path = detail.map { [$0] } ?? []
            detail = nil
        }
    }
}
