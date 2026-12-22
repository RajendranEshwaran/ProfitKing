import SwiftUI

/// Add ticker: search for a symbol and add it to the watchlist. Shown as a sheet.
struct SearchView: View {
    @Bindable var viewModel: SearchViewModel
    @Environment(\.dismiss) private var dismiss
    @FocusState private var isFieldFocused: Bool

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: DesignTokens.Spacing.l) {
                header
                GlassSearchField("Symbol or company", text: $viewModel.query)
                    .focused($isFieldFocused)
                    .onSubmit { Task { await viewModel.searchNow() } }

                if viewModel.trimmedQuery.isEmpty {
                    recents
                } else {
                    resultsSection
                }

                Text("Symbol search by \(viewModel.providerName)")
                    .font(DesignTokens.Typography.micro)
                    .foregroundStyle(DesignTokens.Colors.textTertiary)
                    .frame(maxWidth: .infinity)
            }
            .frame(maxWidth: DesignTokens.Size.readableContentWidth)
            .padding(DesignTokens.Spacing.xl)
            .frame(maxWidth: .infinity)
        }
        .scrollDismissesKeyboard(.interactively)
        .background { AppBackground() }
        .onAppear {
            viewModel.load()
            isFieldFocused = true
        }
    }

    private var header: some View {
        HStack {
            Text("Add ticker")
                .font(DesignTokens.Typography.largeTitle)
                .foregroundStyle(DesignTokens.Colors.textPrimary)
                .accessibilityAddTraits(.isHeader)
            Spacer()
            Button("Cancel") { dismiss() }
                .buttonStyle(TextLinkButtonStyle(emphasis: true))
        }
    }

    @ViewBuilder
    private var recents: some View {
        if !viewModel.recentSearches.isEmpty {
            VStack(alignment: .leading, spacing: DesignTokens.Spacing.s) {
                Text("Recent")
                    .font(DesignTokens.Typography.sectionTitle)
                    .foregroundStyle(DesignTokens.Colors.textPrimary)
                    .accessibilityAddTraits(.isHeader)
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: DesignTokens.Spacing.s) {
                        ForEach(viewModel.recentSearches, id: \.self) { symbol in
                            ChipButton(symbol) { viewModel.useRecent(symbol) }
                        }
                    }
                }
            }
        }
    }

    @ViewBuilder
    private var resultsSection: some View {
        if let message = viewModel.errorMessage {
            GlassCard {
                Text(message)
                    .font(DesignTokens.Typography.rowDetail)
                    .foregroundStyle(DesignTokens.Colors.loss)
            }
            .accessibilityAddTraits(.updatesFrequently)
        } else if viewModel.showsNoResults {
            GlassCard {
                EmptyStateView(systemImage: "magnifyingglass", title: "No matches",
                               message: "Try a ticker like AAPL or a company name.")
            }
        } else if !viewModel.results.isEmpty {
            GlassRowGroup("Results") {
                ForEach(viewModel.results) { match in
                    resultRow(match)
                }
            }
        } else if viewModel.isSearching {
            ProgressView()
                .frame(maxWidth: .infinity)
                .padding(DesignTokens.Spacing.xl)
        }
    }

    private func resultRow(_ match: SymbolMatch) -> some View {
        let watched = viewModel.isWatched(match.symbol)
        return HStack(spacing: DesignTokens.Spacing.m) {
            SymbolAvatar(symbol: match.symbol)
            VStack(alignment: .leading, spacing: DesignTokens.Spacing.xxs / 2) {
                Text(match.symbol)
                    .font(DesignTokens.Typography.rowTitle)
                    .foregroundStyle(DesignTokens.Colors.textPrimary)
                Text("\(match.name) · \(match.exchange)")
                    .font(DesignTokens.Typography.rowDetail)
                    .foregroundStyle(DesignTokens.Colors.textSecondary)
                    .lineLimit(2)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .accessibilityElement(children: .combine)
            if watched {
                Label("Added", systemImage: "checkmark")
                    .font(DesignTokens.Typography.chip)
                    .foregroundStyle(DesignTokens.Colors.gain)
                    .frame(minHeight: DesignTokens.Size.minTapTarget)
            } else {
                Button {
                    viewModel.add(match)
                } label: {
                    Image(systemName: "plus")
                        .font(DesignTokens.Typography.rowTitle)
                        .foregroundStyle(DesignTokens.Colors.accent)
                        .frame(width: DesignTokens.Size.minTapTarget, height: DesignTokens.Size.minTapTarget)
                        .background(DesignTokens.Colors.accentSoft, in: Circle())
                }
                .buttonStyle(.plain)
                .sensoryFeedback(.success, trigger: watched)
                .accessibilityLabel(Text("Add \(match.symbol) to watchlist"))
            }
        }
        .padding(.horizontal, DesignTokens.Spacing.l)
        .padding(.vertical, DesignTokens.Spacing.s)
    }
}

#if DEBUG
@MainActor
private func previewSearch(query: String = "") -> SearchView {
    let store = PreviewData.store()
    let viewModel = SearchViewModel(marketData: SampleMarketDataService(), watchlistStore: store, preferencesStore: store)
    viewModel.query = query
    return SearchView(viewModel: viewModel)
}

#Preview("Light") { previewSearch(query: "NV") }
#Preview("Dark") { previewSearch().preferredColorScheme(.dark) }
#Preview("Large text") { previewSearch(query: "NV").dynamicTypeSize(.accessibility3) }
#endif
