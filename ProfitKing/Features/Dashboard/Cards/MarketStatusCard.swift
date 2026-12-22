import Foundation
import Observation
import SwiftUI

/// State for the market-status card: open or closed, and when that changes.
@Observable
@MainActor
final class MarketStatusCardViewModel {
    private(set) var status: MarketStatus

    private let calendar: MarketCalendar
    private let marketData: any MarketDataService
    private let now: () -> Date
    private static let easternTime = TimeZone(identifier: "America/New_York") ?? .gmt

    init(calendar: MarketCalendar = MarketCalendar(), marketData: any MarketDataService, now: @escaping () -> Date = { .now }) {
        self.calendar = calendar
        self.marketData = marketData
        self.now = now
        self.status = calendar.status(at: now())
    }

    /// "Market open · closes 4:00 PM ET" or "Market closed · opens Mon 9:30 AM ET".
    var statusText: String {
        if status.isOpen {
            let time = status.nextChange.formatted(Date.FormatStyle(timeZone: Self.easternTime).hour().minute())
            return String(localized: "Market open · closes \(time) ET")
        }
        let time = status.nextChange.formatted(Date.FormatStyle(timeZone: Self.easternTime).weekday(.abbreviated).hour().minute())
        return String(localized: "Market closed · opens \(time) ET")
    }

    /// "Live · Finnhub", or a note that prices are samples until a key is added.
    var sourceText: String {
        marketData.isLive
            ? String(localized: "Live · \(marketData.providerName)")
            : String(localized: "Sample data · add API keys in Settings")
    }

    func refresh() {
        status = calendar.status(at: now())
    }

    /// Refreshes every 30 seconds until the calling task is cancelled.
    func run() async {
        while !Task.isCancelled {
            refresh()
            try? await Task.sleep(for: .seconds(30))
        }
    }
}

struct MarketStatusCardView: View {
    let viewModel: MarketStatusCardViewModel

    var body: some View {
        GlassCard(padding: DesignTokens.Spacing.ml) {
            ViewThatFits(in: .horizontal) {
                HStack {
                    StatusLabel(viewModel.statusText, isActive: viewModel.status.isOpen)
                    Spacer(minLength: DesignTokens.Spacing.s)
                    providerLabel
                }
                VStack(alignment: .leading, spacing: DesignTokens.Spacing.xs) {
                    StatusLabel(viewModel.statusText, isActive: viewModel.status.isOpen)
                    providerLabel
                }
            }
        }
        .task { await viewModel.run() }
    }

    private var providerLabel: some View {
        Text(viewModel.sourceText)
            .font(DesignTokens.Typography.micro)
            .foregroundStyle(DesignTokens.Colors.textTertiary)
    }
}

/// Dashboard card: whether the market is open.
struct MarketStatusCard: DashboardCard {
    let viewModel: MarketStatusCardViewModel
    let id = DashboardCardID.marketStatus
    let title = String(localized: "Market status")
    let systemImage = "clock"

    func makeView() -> some View {
        MarketStatusCardView(viewModel: viewModel)
    }
}

#if DEBUG
#Preview("Light") {
    PreviewSurface { MarketStatusCardView(viewModel: MarketStatusCardViewModel(marketData: SampleMarketDataService())) }
}
#Preview("Dark") {
    PreviewSurface { MarketStatusCardView(viewModel: MarketStatusCardViewModel(marketData: SampleMarketDataService())) }
        .preferredColorScheme(.dark)
}
#Preview("Large text") {
    PreviewSurface { MarketStatusCardView(viewModel: MarketStatusCardViewModel(marketData: SampleMarketDataService())) }
        .dynamicTypeSize(.accessibility3)
}
#endif
