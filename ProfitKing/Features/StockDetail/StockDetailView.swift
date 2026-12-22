import SwiftUI

/// Stock detail: price, chart with alert line, stats, and alerts for this stock.
struct StockDetailView: View {
    /// Owned with `@State` so parent redraws, which build a fresh ViewModel, don't replace the loaded one.
    @State private var viewModel: StockDetailViewModel

    init(viewModel: StockDetailViewModel) {
        _viewModel = State(initialValue: viewModel)
    }

    /// As many columns as fit, so figures never wrap mid-number.
    @ScaledMetric(relativeTo: .callout) private var statMinWidth = DesignTokens.Size.statTileMinWidth

    private var statColumns: [GridItem] {
        [GridItem(.adaptive(minimum: statMinWidth), spacing: DesignTokens.Spacing.m, alignment: .leading)]
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: DesignTokens.Spacing.l) {
                priceHeader

                GlassCard {
                    if viewModel.history.isEmpty && viewModel.isLoadingChart {
                        ProgressView().frame(maxWidth: .infinity, minHeight: DesignTokens.Size.chartHeight)
                    } else {
                        PriceChartView(points: viewModel.history, alertLevel: viewModel.chartAlert?.value,
                                       alertLabel: viewModel.chartAlertLabel)
                    }
                    SegmentedPicker("Chart range", options: ChartRange.allCases, selection: $viewModel.range) { $0.label }
                }

                if !viewModel.stats.isEmpty {
                    GlassCard {
                        LazyVGrid(columns: statColumns, alignment: .leading, spacing: DesignTokens.Spacing.m) {
                            ForEach(viewModel.stats, id: \.label) { stat in
                                StatTile(LocalizedStringKey(stat.label), value: stat.value)
                            }
                        }
                    }
                }

                alertsCard

                if let message = viewModel.errorMessage {
                    Text(message)
                        .font(DesignTokens.Typography.rowDetail)
                        .foregroundStyle(DesignTokens.Colors.loss)
                }

                PrimaryButton("Create alert", systemImage: "bell.badge") {
                    viewModel.createAlert()
                }
            }
            .frame(maxWidth: DesignTokens.Size.wideContentWidth)
            .padding(.horizontal, DesignTokens.Spacing.xl)
            .padding(.bottom, DesignTokens.Spacing.xxl)
            .frame(maxWidth: .infinity)
        }
        .background { AppBackground() }
        .navigationTitle(viewModel.symbol)
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .primaryAction) {
                Button {
                    viewModel.toggleWatchlist()
                } label: {
                    Image(systemName: viewModel.isWatched ? "star.fill" : "star")
                }
                .accessibilityLabel(viewModel.isWatched ? Text("Remove from watchlist") : Text("Add to watchlist"))
                .sensoryFeedback(.selection, trigger: viewModel.isWatched)
            }
        }
        .tint(DesignTokens.Colors.accent)
        .sheet(item: $viewModel.editor) { editor in
            AlertEditorView(viewModel: editor)
        }
        .task { await viewModel.run() }
    }

    private var priceHeader: some View {
        VStack(alignment: .leading, spacing: DesignTokens.Spacing.xxs) {
            Text(viewModel.headline)
                .font(DesignTokens.Typography.chip)
                .foregroundStyle(DesignTokens.Colors.textTertiary)
            if let name = viewModel.quote?.name {
                Text(name)
                    .font(DesignTokens.Typography.sectionTitle)
                    .foregroundStyle(DesignTokens.Colors.textPrimary)
            }
            Text(viewModel.priceText)
                .font(DesignTokens.Typography.priceHero)
                .foregroundStyle(DesignTokens.Colors.textPrimary)
                .contentTransition(.numericText())
            if let change = viewModel.changeText, let quote = viewModel.quote {
                Text(change)
                    .font(DesignTokens.Typography.numeric)
                    .foregroundStyle(quote.isUp ? DesignTokens.Colors.gain : DesignTokens.Colors.loss)
                TimelineView(.periodic(from: .now, by: 1)) { context in
                    Text("Live · updated \(Self.elapsed(since: quote.updatedAt, now: context.date)) ago")
                        .font(DesignTokens.Typography.micro)
                        .foregroundStyle(DesignTokens.Colors.textTertiary)
                }
            }
        }
        .accessibilityElement(children: .combine)
    }

    private var alertsCard: some View {
        GlassCard("Alerts", accessory: {
            Button("All") { viewModel.showAllAlerts() }
                .buttonStyle(TextLinkButtonStyle(emphasis: true))
        }) {
            if viewModel.alerts.isEmpty {
                Text("No alerts on \(viewModel.symbol) yet.")
                    .font(DesignTokens.Typography.rowDetail)
                    .foregroundStyle(DesignTokens.Colors.textSecondary)
            } else {
                ForEach(viewModel.alerts) { alert in
                    Button {
                        viewModel.edit(alert)
                    } label: {
                        HStack {
                            IconBadge(systemImage: "bell")
                            VStack(alignment: .leading, spacing: DesignTokens.Spacing.xxs / 2) {
                                Text(alert.condition.summary(value: alert.value).capitalizedFirst)
                                    .font(DesignTokens.Typography.rowTitle)
                                    .foregroundStyle(DesignTokens.Colors.textPrimary)
                                Text(alert.repeatRule.shortLabel)
                                    .font(DesignTokens.Typography.rowDetail)
                                    .foregroundStyle(DesignTokens.Colors.textSecondary)
                            }
                            Spacer(minLength: DesignTokens.Spacing.s)
                            Text(viewModel.distanceText(for: alert))
                                .font(DesignTokens.Typography.chip)
                                .foregroundStyle(DesignTokens.Colors.accent)
                        }
                        .frame(minHeight: DesignTokens.Size.minTapTarget)
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .accessibilityElement(children: .combine)
                    .accessibilityHint(Text("Edits this alert"))
                }
            }
        }
    }

    private static func elapsed(since date: Date, now: Date) -> String {
        let seconds = max(0, Int(now.timeIntervalSince(date)))
        return Duration.seconds(seconds).formatted(.units(allowed: [.minutes, .seconds], width: .narrow, maximumUnitCount: 1))
    }
}

extension AlertEditorViewModel: Identifiable {
    nonisolated var id: ObjectIdentifier { ObjectIdentifier(self) }
}

private extension String {
    var capitalizedFirst: String { prefix(1).uppercased() + dropFirst() }
}

#if DEBUG
@MainActor
private func previewDetail() -> some View {
    let store = PreviewData.store()
    return NavigationStack {
        StockDetailView(viewModel: StockDetailViewModel(
            symbol: "NVDA", marketData: SampleMarketDataService(), watchlistStore: store, alertStore: store,
            onShowAllAlerts: {}
        ))
    }
}

#Preview("Light") { previewDetail() }
#Preview("Dark") { previewDetail().preferredColorScheme(.dark) }
#Preview("Large text") { previewDetail().dynamicTypeSize(.accessibility3) }
#endif
