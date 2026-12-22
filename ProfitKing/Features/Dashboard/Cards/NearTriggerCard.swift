import Foundation
import Observation
import SwiftUI

/// State for the "alerts near trigger" card.
@Observable
@MainActor
final class NearTriggerCardViewModel {
    /// An alert within `threshold` percent of firing.
    struct NearAlert: Identifiable, Equatable {
        var id: UUID { alert.id }
        let alert: PriceAlert
        let distancePercent: Double
    }

    /// Alerts this close to firing, in percent, count as near.
    static let threshold = 1.5

    private(set) var alerts: [PriceAlert] = []
    let live: LiveQuotes

    private let alertStore: any AlertStore
    private let onShowAlerts: () -> Void

    init(alertStore: any AlertStore, marketData: any MarketDataService, onShowAlerts: @escaping () -> Void) {
        self.alertStore = alertStore
        self.live = LiveQuotes(marketData: marketData)
        self.onShowAlerts = onShowAlerts
    }

    /// Enabled alerts within the threshold, closest first.
    var nearAlerts: [NearAlert] {
        alerts.filter(\.isEnabled).compactMap { alert in
            guard let quote = live.quotes[alert.symbol] else { return nil }
            let distance = alert.distancePercent(price: quote.price, previousClose: quote.previousClose)
            return distance < Self.threshold ? NearAlert(alert: alert, distancePercent: distance) : nil
        }
        .sorted { $0.distancePercent < $1.distancePercent }
    }

    var headline: String {
        let count = nearAlerts.count
        if count == 0 { return String(localized: "No alerts near trigger") }
        return count == 1
            ? String(localized: "1 alert near trigger")
            : String(localized: "\(count) alerts near trigger")
    }

    var detail: String {
        let near = nearAlerts
        guard !near.isEmpty else {
            return String(localized: "We'll flag alerts within \(PriceFormat.unsignedPercent(Self.threshold)) of firing.")
        }
        return near.prefix(3).map {
            String(localized: "\($0.alert.symbol) within \(PriceFormat.unsignedPercent($0.distancePercent))")
        }
        .joined(separator: " · ")
    }

    /// Changes when the card should reload; the view restarts `run()` on change.
    private(set) var refreshID = 0

    /// Reloads from storage and restarts the price stream.
    func refresh() {
        refreshID += 1
    }

    private var symbols: [String] {
        Array(Set(alerts.filter(\.isEnabled).map(\.symbol))).sorted()
    }

    /// Reloads alerts, then follows their prices until the calling task is cancelled.
    func run() async {
        alerts = (try? alertStore.alerts()) ?? []
        await live.follow(symbols)
    }

    func showAlertsTapped() {
        onShowAlerts()
    }
}

struct NearTriggerCardView: View {
    let viewModel: NearTriggerCardViewModel

    var body: some View {
        Button {
            viewModel.showAlertsTapped()
        } label: {
            GlassCard(padding: DesignTokens.Spacing.ml) {
                HStack(spacing: DesignTokens.Spacing.m) {
                    IconBadge(systemImage: viewModel.nearAlerts.isEmpty ? "bell" : "bell.badge")
                    VStack(alignment: .leading, spacing: DesignTokens.Spacing.xxs / 2) {
                        Text(viewModel.headline)
                            .font(DesignTokens.Typography.rowTitle)
                            .foregroundStyle(DesignTokens.Colors.textPrimary)
                        Text(viewModel.detail)
                            .font(DesignTokens.Typography.rowDetail)
                            .foregroundStyle(DesignTokens.Colors.textSecondary)
                    }
                    Spacer(minLength: DesignTokens.Spacing.s)
                    Image(systemName: "chevron.right")
                        .font(DesignTokens.Typography.micro)
                        .foregroundStyle(DesignTokens.Colors.textTertiary)
                        .accessibilityHidden(true)
                }
            }
        }
        .buttonStyle(.plain)
        .accessibilityElement(children: .combine)
        .accessibilityHint(Text("Shows your alerts"))
        .task(id: viewModel.refreshID) { await viewModel.run() }
    }
}

/// Dashboard card: alerts close to firing.
struct NearTriggerCard: DashboardCard {
    let viewModel: NearTriggerCardViewModel
    let id = DashboardCardID.nearTrigger
    let title = String(localized: "Alerts near trigger")
    let systemImage = "bell.badge"

    func makeView() -> some View {
        NearTriggerCardView(viewModel: viewModel)
    }
}

#if DEBUG
@MainActor
private func previewNearTrigger() -> NearTriggerCardView {
    NearTriggerCardView(viewModel: NearTriggerCardViewModel(
        alertStore: PreviewData.store(),
        marketData: SampleMarketDataService(),
        onShowAlerts: {}
    ))
}

#Preview("Light") { PreviewSurface { previewNearTrigger() } }
#Preview("Dark") { PreviewSurface { previewNearTrigger() }.preferredColorScheme(.dark) }
#Preview("Large text") { PreviewSurface { previewNearTrigger() }.dynamicTypeSize(.accessibility3) }
#endif
