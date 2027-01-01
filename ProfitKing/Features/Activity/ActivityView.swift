import SwiftUI

/// The Activity tab: a feed of alerts that fired.
struct ActivityView: View {
    let viewModel: ActivityViewModel

    var body: some View {
        ScreenScaffold("Activity", trailing: {
            if viewModel.hasUnread {
                Button("Mark all read") { viewModel.markAllRead() }
                    .buttonStyle(TextLinkButtonStyle(emphasis: true))
            }
        }) {
            if let message = viewModel.errorMessage {
                Text(message)
                    .font(DesignTokens.Typography.rowDetail)
                    .foregroundStyle(DesignTokens.Colors.loss)
            }
            if viewModel.events.isEmpty {
                GlassCard {
                    EmptyStateView(systemImage: "clock.arrow.circlepath", title: "Nothing yet",
                                   message: "When an alert fires, it shows up here.")
                }
            } else {
                ForEach(viewModel.sections) { section in
                    GlassRowGroup(LocalizedStringKey(section.title)) {
                        ForEach(section.events) { event in
                            row(event)
                        }
                    }
                }
            }
        }
        .onAppear { viewModel.load() }
    }

    private func row(_ event: AlertEvent) -> some View {
        Button {
            viewModel.open(event)
        } label: {
            HStack(spacing: DesignTokens.Spacing.m) {
                badge(for: event)
                VStack(alignment: .leading, spacing: DesignTokens.Spacing.xxs / 2) {
                    Text(event.title)
                        .font(DesignTokens.Typography.rowTitle)
                        .foregroundStyle(DesignTokens.Colors.textPrimary)
                    Text(event.subtitle)
                        .font(DesignTokens.Typography.rowDetail)
                        .foregroundStyle(DesignTokens.Colors.textSecondary)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                VStack(alignment: .trailing, spacing: DesignTokens.Spacing.xs) {
                    Text(viewModel.timeText(for: event))
                        .font(DesignTokens.Typography.micro)
                        .foregroundStyle(DesignTokens.Colors.textTertiary)
                    if !event.isRead {
                        UnreadDot()
                    }
                }
            }
            .padding(.horizontal, DesignTokens.Spacing.l)
            .padding(.vertical, DesignTokens.Spacing.m)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityElement(children: .combine)
        .accessibilityHint(Text("Opens \(event.symbol)"))
    }

    @ViewBuilder
    private func badge(for event: AlertEvent) -> some View {
        switch event.condition {
        case .above, .percentRise:
            IconBadge(systemImage: "arrow.up.right", foreground: DesignTokens.Colors.gain, background: DesignTokens.Colors.gainSoft)
        case .below, .percentDrop:
            IconBadge(systemImage: "arrow.down.right", foreground: DesignTokens.Colors.loss, background: DesignTokens.Colors.lossSoft)
        case .percentMove:
            IconBadge(systemImage: "waveform.path.ecg")
        }
    }
}

#if DEBUG
@MainActor
private func previewActivity() -> some View {
    NavigationStack {
        ActivityView(viewModel: ActivityViewModel(activityStore: PreviewData.store(), onOpenStock: { _ in }))
    }
}

#Preview("Light") { previewActivity() }
#Preview("Dark") { previewActivity().preferredColorScheme(.dark) }
#Preview("Large text") { previewActivity().dynamicTypeSize(.accessibility3) }
#endif
