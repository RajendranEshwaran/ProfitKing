import SwiftUI

/// Lets the user write an alert as a sentence, then review what was understood before adding it.
struct DescribeAlertCard: View {
    @Bindable var viewModel: DescribeAlertViewModel

    var body: some View {
        GlassCard("Describe an alert", accessory: {
            TagLabel("AI · on-device", systemImage: "sparkle")
        }) {
            if let message = viewModel.unavailableMessage {
                Text(message)
                    .font(DesignTokens.Typography.rowDetail)
                    .foregroundStyle(DesignTokens.Colors.textSecondary)
            } else {
                input
                suggestions
                result
            }
        }
        .onChange(of: viewModel.phase) { _, phase in
            switch phase {
            case .failed(let message): AccessibilityNotification.Announcement(message).post()
            case .understood: AccessibilityNotification.Announcement(String(localized: "Alert understood. Review it below.")).post()
            case .idle, .reading: break
            }
        }
    }

    private var input: some View {
        HStack(spacing: DesignTokens.Spacing.s) {
            GlassTextField("Describe an alert", text: $viewModel.text, prompt: "Tell me if NVDA drops 5%", showsLabel: false)
                .submitLabel(.go)
                .onSubmit { submit() }
            IconButton(systemImage: "arrow.right", accessibilityLabel: "Read my alert", style: .accentSquare,
                       isLoading: viewModel.phase == .reading) { submit() }
                .disabled(!viewModel.canSubmit)
        }
    }

    private var suggestions: some View {
        ScrollView(.horizontal) {
            HStack(spacing: DesignTokens.Spacing.s) {
                ForEach(viewModel.suggestions, id: \.self) { suggestion in
                    ChipButton(suggestion) { Task { await viewModel.useSuggestion(suggestion) } }
                }
            }
        }
        .scrollIndicators(.hidden)
    }

    @ViewBuilder
    private var result: some View {
        switch viewModel.phase {
        case .idle, .reading:
            EmptyView()
        case .failed(let message):
            Text(message)
                .font(DesignTokens.Typography.rowDetail)
                .foregroundStyle(DesignTokens.Colors.loss)
        case .understood(let draft):
            SummaryPanel("Here's the alert I understood",
                         rows: viewModel.details(of: draft).map { ($0.label, $0.value) }) {
                ViewThatFits(in: .horizontal) {
                    HStack(spacing: DesignTokens.Spacing.s) { actions }
                    VStack(spacing: DesignTokens.Spacing.s) { actions }
                }
            }
        }
    }

    @ViewBuilder
    private var actions: some View {
        SecondaryButton("Edit details") { viewModel.edit() }
        PrimaryButton("Add alert") { viewModel.add() }
    }

    private func submit() {
        Task { await viewModel.submit() }
    }
}

#if DEBUG
private struct DescribeAlertCardPreview: View {
    @State private var viewModel: DescribeAlertViewModel

    init() {
        let store = PreviewData.store()
        _viewModel = State(initialValue: DescribeAlertViewModel(
            interpreter: PreviewAlertInterpreter(), marketData: SampleMarketDataService(),
            alertStore: store, watchlistStore: store, onAdded: {}, onEdit: { _ in }
        ))
    }

    var body: some View {
        PreviewSurface { DescribeAlertCard(viewModel: viewModel) }
            .task {
                viewModel.reload()
                await viewModel.useSuggestion(viewModel.suggestions[0])
            }
    }
}

#Preview("Light") { DescribeAlertCardPreview() }
#Preview("Dark") { DescribeAlertCardPreview().preferredColorScheme(.dark) }
#Preview("Large text") { DescribeAlertCardPreview().dynamicTypeSize(.accessibility3) }
#endif
