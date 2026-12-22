import Foundation
import Observation
import SwiftUI

/// How the My stocks card orders its rows.
enum StockSortOrder: String, CaseIterable, Sendable {
    case added
    case symbol
    case change

    var label: String {
        switch self {
        case .added: String(localized: "Added")
        case .symbol: String(localized: "A–Z")
        case .change: String(localized: "% change")
        }
    }
}

/// State for the My stocks card: the watchlist with live prices.
@Observable
@MainActor
final class MyStocksCardViewModel {
    private(set) var entries: [WatchlistEntry] = []
    private(set) var alertedSymbols: Set<String> = []
    private(set) var sparklines: [String: [Double]] = [:]
    var sortOrder: StockSortOrder = .added
    let live: LiveQuotes

    private let watchlistStore: any WatchlistStore
    private let alertStore: any AlertStore
    private let marketData: any MarketDataService
    private let onSelect: (String) -> Void
    private let onAdd: () -> Void

    init(
        watchlistStore: any WatchlistStore,
        alertStore: any AlertStore,
        marketData: any MarketDataService,
        onSelect: @escaping (String) -> Void,
        onAdd: @escaping () -> Void
    ) {
        self.watchlistStore = watchlistStore
        self.alertStore = alertStore
        self.marketData = marketData
        self.live = LiveQuotes(marketData: marketData)
        self.onSelect = onSelect
        self.onAdd = onAdd
    }

    /// Entries in the chosen order.
    var sortedEntries: [WatchlistEntry] {
        switch sortOrder {
        case .added: entries
        case .symbol: entries.sorted { $0.symbol < $1.symbol }
        case .change:
            entries.sorted {
                (live.quotes[$0.symbol]?.changePercent ?? 0) > (live.quotes[$1.symbol]?.changePercent ?? 0)
            }
        }
    }

    /// Changes when the card should reload; the view restarts `run()` on change.
    private(set) var refreshID = 0

    /// Reloads from storage and restarts the price stream.
    func refresh() {
        refreshID += 1
    }

    var isEmpty: Bool { entries.isEmpty }

    func priceText(for symbol: String) -> String {
        live.quotes[symbol].map { PriceFormat.price($0.price) } ?? "—"
    }

    func changePercent(for symbol: String) -> Double? {
        live.quotes[symbol]?.changePercent
    }

    /// Reloads the watchlist and alerts, then follows prices until the calling task is cancelled.
    func run() async {
        reload()
        await loadSparklines()
        await live.follow(entries.map(\.symbol))
    }

    func reload() {
        entries = (try? watchlistStore.watchlist()) ?? []
        alertedSymbols = Set(((try? alertStore.alerts()) ?? []).filter(\.isEnabled).map(\.symbol))
    }

    func select(_ symbol: String) {
        onSelect(symbol)
    }

    func addTapped() {
        onAdd()
    }

    /// Removes a stock from the watchlist.
    func remove(_ symbol: String) {
        try? watchlistStore.removeFromWatchlist(symbol: symbol)
        entries.removeAll { $0.symbol == symbol }
    }

    private func loadSparklines() async {
        for entry in entries where sparklines[entry.symbol] == nil {
            if let points = try? await marketData.history(for: entry.symbol, range: .day) {
                sparklines[entry.symbol] = Self.downsample(points.map(\.price), to: 24)
            }
        }
    }

    /// Keeps about `count` evenly spaced values, so sparklines stay light.
    static func downsample(_ values: [Double], to count: Int) -> [Double] {
        guard values.count > count, count > 1 else { return values }
        let step = Double(values.count - 1) / Double(count - 1)
        return (0..<count).map { values[Int((Double($0) * step).rounded())] }
    }
}

struct MyStocksCardView: View {
    @Bindable var viewModel: MyStocksCardViewModel

    var body: some View {
        GlassCard("My stocks", padding: 0, accessory: { sortMenu }) {
            if viewModel.isEmpty {
                EmptyStateView(systemImage: "star", title: "Your watchlist is empty",
                               message: "Add a ticker to follow its price.", actionTitle: "Add ticker") {
                    viewModel.addTapped()
                }
            } else {
                VStack(spacing: 0) {
                    if let message = viewModel.live.errorMessage {
                        Label(message, systemImage: "exclamationmark.triangle.fill")
                            .font(DesignTokens.Typography.caption)
                            .foregroundStyle(DesignTokens.Colors.loss)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .fixedSize(horizontal: false, vertical: true)
                            .padding(.horizontal, DesignTokens.Spacing.l)
                            .padding(.vertical, DesignTokens.Spacing.s)
                    }
                    ForEach(viewModel.sortedEntries) { entry in
                        Button {
                            viewModel.select(entry.symbol)
                        } label: {
                            StockRow(
                                symbol: entry.symbol,
                                name: entry.name,
                                price: viewModel.priceText(for: entry.symbol),
                                changePercent: viewModel.changePercent(for: entry.symbol),
                                sparkline: viewModel.sparklines[entry.symbol] ?? [],
                                hasAlert: viewModel.alertedSymbols.contains(entry.symbol)
                            )
                        }
                        .buttonStyle(.plain)
                        .contextMenu {
                            Button("Remove from watchlist", systemImage: "trash", role: .destructive) {
                                viewModel.remove(entry.symbol)
                            }
                        }
                        .accessibilityAction(named: Text("Remove from watchlist")) {
                            viewModel.remove(entry.symbol)
                        }
                        if entry.id != viewModel.sortedEntries.last?.id {
                            Rectangle()
                                .fill(DesignTokens.Colors.divider)
                                .frame(height: DesignTokens.Border.hairline)
                                .padding(.leading, DesignTokens.Spacing.l)
                        }
                    }
                }
                .padding(.bottom, DesignTokens.Spacing.xs)
            }
        }
        .task(id: viewModel.refreshID) { await viewModel.run() }
    }

    private var sortMenu: some View {
        Menu {
            Picker("Sort by", selection: $viewModel.sortOrder) {
                ForEach(StockSortOrder.allCases, id: \.self) { order in
                    Text(order.label).tag(order)
                }
            }
        } label: {
            Label("Sort: \(viewModel.sortOrder.label)", systemImage: "arrow.up.arrow.down")
                .font(DesignTokens.Typography.caption)
                .foregroundStyle(DesignTokens.Colors.textTertiary)
                .frame(minHeight: DesignTokens.Size.minTapTarget)
        }
        .padding(.trailing, DesignTokens.Spacing.l)
        .padding(.top, DesignTokens.Spacing.xs)
    }
}

/// Dashboard card: the watchlist with live prices.
struct MyStocksCard: DashboardCard {
    let viewModel: MyStocksCardViewModel
    let id = DashboardCardID.myStocks
    let title = String(localized: "My stocks")
    let systemImage = "star"

    func makeView() -> some View {
        MyStocksCardView(viewModel: viewModel)
    }
}

#if DEBUG
@MainActor
private func previewMyStocks() -> MyStocksCardView {
    let store = PreviewData.store()
    return MyStocksCardView(viewModel: MyStocksCardViewModel(
        watchlistStore: store, alertStore: store, marketData: SampleMarketDataService(),
        onSelect: { _ in }, onAdd: {}
    ))
}

#Preview("Light") { PreviewSurface { previewMyStocks() } }
#Preview("Dark") { PreviewSurface { previewMyStocks() }.preferredColorScheme(.dark) }
#Preview("Large text") { PreviewSurface { previewMyStocks() }.dynamicTypeSize(.accessibility3) }
#endif
