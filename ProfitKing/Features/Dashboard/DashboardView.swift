import SwiftUI

/// The Watchlist tab: renders whatever cards the registry holds, in the saved order.
struct DashboardView: View {
    let registry: CardRegistry
    let onAddTicker: () -> Void
    @State private var isCustomizing = false

    var body: some View {
        ScreenScaffold("Watchlist", trailing: {
            HStack(spacing: DesignTokens.Spacing.s) {
                Button {
                    isCustomizing = true
                } label: {
                    Image(systemName: "slider.horizontal.3")
                        .font(DesignTokens.Typography.sectionTitle)
                        .foregroundStyle(DesignTokens.Colors.accent)
                        .frame(width: DesignTokens.Size.minTapTarget, height: DesignTokens.Size.minTapTarget)
                        .glassSurface(cornerRadius: DesignTokens.Size.minTapTarget, showsShadow: false)
                }
                .buttonStyle(.plain)
                .accessibilityLabel(Text("Customize dashboard"))
                IconButton(systemImage: "plus", accessibilityLabel: "Add ticker", action: onAddTicker)
            }
        }) {
            if registry.visibleCards.isEmpty {
                GlassCard {
                    EmptyStateView(systemImage: "square.grid.2x2", title: "No cards on your dashboard",
                                   message: "Choose which cards to show.", actionTitle: "Customize") {
                        isCustomizing = true
                    }
                }
            } else {
                ForEach(registry.visibleCards) { card in
                    card.makeView()
                }
            }
        }
        .sheet(isPresented: $isCustomizing) {
            CustomizeDashboardView(registry: registry)
        }
    }
}

/// A sheet to show, hide and reorder dashboard cards.
struct CustomizeDashboardView: View {
    let registry: CardRegistry
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            List {
                Section {
                    ForEach(registry.visibleCards) { card in
                        HStack {
                            Label(card.title, systemImage: card.systemImage)
                            Spacer()
                            Button {
                                registry.hide(card.id)
                            } label: {
                                Image(systemName: "minus.circle.fill")
                                    .foregroundStyle(DesignTokens.Colors.loss)
                                    .frame(width: DesignTokens.Size.minTapTarget, height: DesignTokens.Size.minTapTarget)
                            }
                            .buttonStyle(.plain)
                            .accessibilityLabel(Text("Hide \(card.title)"))
                        }
                    }
                    .onMove { registry.move(fromOffsets: $0, toOffset: $1) }
                } header: {
                    Text("Shown")
                } footer: {
                    Text("Drag to reorder. Your order is saved on this device.")
                }
                if !registry.hiddenCards.isEmpty {
                    Section("Hidden") {
                        ForEach(registry.hiddenCards) { card in
                            HStack {
                                Label(card.title, systemImage: card.systemImage)
                                    .foregroundStyle(DesignTokens.Colors.textSecondary)
                                Spacer()
                                Button {
                                    registry.show(card.id)
                                } label: {
                                    Image(systemName: "plus.circle.fill")
                                        .foregroundStyle(DesignTokens.Colors.gain)
                                        .frame(width: DesignTokens.Size.minTapTarget, height: DesignTokens.Size.minTapTarget)
                                }
                                .buttonStyle(.plain)
                                .accessibilityLabel(Text("Show \(card.title)"))
                            }
                        }
                    }
                }
            }
            .environment(\.editMode, .constant(.active))
            .navigationTitle("Customize dashboard")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Done") { dismiss() }
                }
            }
        }
        .tint(DesignTokens.Colors.accent)
    }
}

#if DEBUG
@MainActor
private func previewDashboard() -> some View {
    let store = PreviewData.store()
    let market = SampleMarketDataService()
    let registry = CardRegistry(layoutStore: store)
    registry.register(MarketStatusCard(viewModel: MarketStatusCardViewModel(providerName: market.providerName)))
    registry.register(NearTriggerCard(viewModel: NearTriggerCardViewModel(alertStore: store, marketData: market, onShowAlerts: {})))
    registry.register(MyStocksCard(viewModel: MyStocksCardViewModel(
        watchlistStore: store, alertStore: store, marketData: market, onSelect: { _ in }, onAdd: {})))
    return NavigationStack { DashboardView(registry: registry, onAddTicker: {}) }
}

#Preview("Light") { previewDashboard() }
#Preview("Dark") { previewDashboard().preferredColorScheme(.dark) }
#Preview("Large text") { previewDashboard().dynamicTypeSize(.accessibility3) }
#endif
