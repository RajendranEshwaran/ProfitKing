import SwiftUI

/// A friendly placeholder for an empty list, with an optional action.
struct EmptyStateView: View {
    private let systemImage: String
    private let title: LocalizedStringKey
    private let message: LocalizedStringKey
    private let actionTitle: LocalizedStringKey?
    private let action: (() -> Void)?

    /// - Parameters:
    ///   - systemImage: SF Symbol shown above the title.
    ///   - title: What is empty.
    ///   - message: What to do about it.
    ///   - actionTitle: Label of an optional button.
    ///   - action: Runs when the button is tapped.
    init(
        systemImage: String,
        title: LocalizedStringKey,
        message: LocalizedStringKey,
        actionTitle: LocalizedStringKey? = nil,
        action: (() -> Void)? = nil
    ) {
        self.systemImage = systemImage
        self.title = title
        self.message = message
        self.actionTitle = actionTitle
        self.action = action
    }

    var body: some View {
        VStack(spacing: DesignTokens.Spacing.m) {
            IconBadge(systemImage: systemImage)
            Text(title)
                .font(DesignTokens.Typography.sectionTitle)
                .foregroundStyle(DesignTokens.Colors.textPrimary)
            Text(message)
                .font(DesignTokens.Typography.rowDetail)
                .foregroundStyle(DesignTokens.Colors.textSecondary)
                .multilineTextAlignment(.center)
            if let actionTitle, let action {
                Button(actionTitle, action: action)
                    .buttonStyle(TextLinkButtonStyle(emphasis: true))
            }
        }
        .padding(DesignTokens.Spacing.xxl)
        .frame(maxWidth: .infinity)
    }
}

#if DEBUG
private struct EmptyStatePreview: View {
    var body: some View {
        PreviewSurface {
            GlassCard {
                EmptyStateView(systemImage: "bell", title: "No alerts yet",
                               message: "Open a stock and tap Create alert.", actionTitle: "Add a stock") {}
            }
        }
    }
}

#Preview("Light") { EmptyStatePreview() }
#Preview("Dark") { EmptyStatePreview().preferredColorScheme(.dark) }
#Preview("Large text") { EmptyStatePreview().dynamicTypeSize(.accessibility3) }
#endif
