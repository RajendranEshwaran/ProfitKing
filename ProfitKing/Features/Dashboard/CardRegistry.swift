import Foundation
import Observation
import SwiftUI // Array.move(fromOffsets:toOffset:)

/// Holds every dashboard card and which of them show, in order.
/// Cards can be registered, shown, hidden and reordered while the app runs;
/// the order is saved through `DashboardLayoutStore`.
@Observable
@MainActor
final class CardRegistry {
    private var cards: [DashboardCardID: AnyDashboardCard] = [:]
    /// Registration order, used for new cards and for hidden ones.
    private var registrationOrder: [DashboardCardID] = []
    private(set) var visibleIDs: [DashboardCardID] = []
    private var savedLayout: DashboardLayout?

    private let layoutStore: any DashboardLayoutStore

    /// - Parameter layoutStore: Loads and saves the card order.
    init(layoutStore: any DashboardLayoutStore) {
        self.layoutStore = layoutStore
        savedLayout = try? layoutStore.dashboardLayout()
    }

    /// Cards on the dashboard, in order.
    var visibleCards: [AnyDashboardCard] {
        visibleIDs.compactMap { cards[$0] }
    }

    /// Registered cards that are hidden, in registration order.
    var hiddenCards: [AnyDashboardCard] {
        registrationOrder.filter { !visibleIDs.contains($0) }.compactMap { cards[$0] }
    }

    /// Adds a card. It shows unless the saved layout hid it. Registering an existing ID replaces it.
    func register(_ card: some DashboardCard) {
        let erased = AnyDashboardCard(card)
        let isNew = cards[erased.id] == nil
        cards[erased.id] = erased
        guard isNew else { return }
        registrationOrder.append(erased.id)
        if let savedLayout {
            visibleIDs = savedLayout.visibleCardIDs.map(DashboardCardID.init(rawValue:)).filter { cards[$0] != nil }
        } else {
            visibleIDs.append(erased.id)
        }
    }

    /// Removes a card from the dashboard. It stays registered and can be shown again.
    func hide(_ id: DashboardCardID) {
        visibleIDs.removeAll { $0 == id }
        save()
    }

    /// Puts a hidden card back at the end of the dashboard.
    func show(_ id: DashboardCardID) {
        guard cards[id] != nil, !visibleIDs.contains(id) else { return }
        visibleIDs.append(id)
        save()
    }

    /// Reorders visible cards, as `List.onMove` reports it.
    func move(fromOffsets source: IndexSet, toOffset destination: Int) {
        visibleIDs.move(fromOffsets: source, toOffset: destination)
        save()
    }

    private func save() {
        let layout = DashboardLayout(visibleCardIDs: visibleIDs.map(\.rawValue))
        savedLayout = layout
        try? layoutStore.saveDashboardLayout(layout)
    }
}
