import SwiftUI

/// The Alerts tab: every alert, a switch to pause it, and how far it is from firing.
struct AlertsView: View {
    @Bindable var viewModel: AlertsViewModel

    var body: some View {
        ScreenScaffold("Alerts", trailing: {
            IconButton(systemImage: "plus", accessibilityLabel: "New alert") { viewModel.newAlertTapped() }
        }) {
            Text(viewModel.summary)
                .font(DesignTokens.Typography.rowDetail)
                .foregroundStyle(DesignTokens.Colors.textSecondary)

            if let message = viewModel.errorMessage {
                Text(message)
                    .font(DesignTokens.Typography.rowDetail)
                    .foregroundStyle(DesignTokens.Colors.loss)
            }

            if viewModel.alerts.isEmpty {
                GlassCard {
                    EmptyStateView(systemImage: "bell", title: "No alerts yet",
                                   message: "Open a stock and tap Create alert, or add a ticker first.",
                                   actionTitle: "Add ticker") { viewModel.addTapped() }
                }
            } else {
                GlassRowGroup {
                    ForEach(viewModel.alerts) { alert in
                        row(alert)
                    }
                }
            }
        }
        .sheet(item: $viewModel.editor) { editor in
            AlertEditorView(viewModel: editor)
        }
        .confirmationDialog("New alert for", isPresented: $viewModel.isPickingStock, titleVisibility: .visible) {
            ForEach(viewModel.pickableSymbols, id: \.self) { symbol in
                Button(symbol) { Task { await viewModel.createAlert(for: symbol) } }
            }
        }
        .task(id: viewModel.refreshID) { await viewModel.run() }
    }

    private func row(_ alert: PriceAlert) -> some View {
        VStack(alignment: .leading, spacing: DesignTokens.Spacing.s) {
            HStack(spacing: DesignTokens.Spacing.m) {
                Button {
                    viewModel.edit(alert)
                } label: {
                    VStack(alignment: .leading, spacing: DesignTokens.Spacing.xxs / 2) {
                        Text("\(alert.symbol) \(alert.condition.summary(value: alert.value))")
                            .font(DesignTokens.Typography.rowTitle)
                            .foregroundStyle(alert.isEnabled ? DesignTokens.Colors.textPrimary : DesignTokens.Colors.textSecondary)
                        Text([viewModel.name(for: alert.symbol), alert.repeatRule.shortLabel]
                            .filter { !$0.isEmpty }.joined(separator: " · "))
                            .font(DesignTokens.Typography.rowDetail)
                            .foregroundStyle(DesignTokens.Colors.textSecondary)
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityHint(Text("Edits this alert"))

                Toggle(isOn: Binding(
                    get: { alert.isEnabled },
                    set: { viewModel.setEnabled($0, for: alert) }
                )) {
                    Text("\(alert.symbol) alert on")
                }
                .labelsHidden()
                .tint(DesignTokens.Colors.gain)
            }
            HStack(spacing: DesignTokens.Spacing.m) {
                MeterBar(fraction: viewModel.proximity(for: alert),
                         tint: alert.isEnabled ? DesignTokens.Colors.accent : DesignTokens.Colors.inactive)
                Text(viewModel.distanceText(for: alert))
                    .font(DesignTokens.Typography.micro)
                    .foregroundStyle(DesignTokens.Colors.textTertiary)
                    .fixedSize()
            }
            .accessibilityElement(children: .combine)
        }
        .padding(.horizontal, DesignTokens.Spacing.l)
        .padding(.vertical, DesignTokens.Spacing.m)
        .contextMenu {
            Button("Open \(alert.symbol)", systemImage: "chart.line.uptrend.xyaxis") { viewModel.openStock(alert.symbol) }
            Button("Edit", systemImage: "pencil") { viewModel.edit(alert) }
            Button("Delete", systemImage: "trash", role: .destructive) { viewModel.delete(alert) }
        }
        .accessibilityAction(named: Text("Open \(alert.symbol)")) { viewModel.openStock(alert.symbol) }
        .accessibilityAction(named: Text("Delete")) { viewModel.delete(alert) }
    }
}

#if DEBUG
@MainActor
private func previewAlerts() -> some View {
    let store = PreviewData.store()
    return NavigationStack {
        AlertsView(viewModel: AlertsViewModel(
            alertStore: store, watchlistStore: store, marketData: SampleMarketDataService(),
            onOpenStock: { _ in }, onAddTicker: {}
        ))
    }
}

#Preview("Light") { previewAlerts() }
#Preview("Dark") { previewAlerts().preferredColorScheme(.dark) }
#Preview("Large text") { previewAlerts().dynamicTypeSize(.accessibility3) }
#endif
