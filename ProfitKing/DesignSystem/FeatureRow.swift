import SwiftUI

/// An icon with a title and one line of explanation, as the feature list on Onboarding.
struct FeatureRow: View {
    private let systemImage: String
    private let title: LocalizedStringKey
    private let detail: LocalizedStringKey

    /// - Parameters:
    ///   - systemImage: SF Symbol name.
    ///   - title: Feature name.
    ///   - detail: One line about it.
    init(systemImage: String, title: LocalizedStringKey, detail: LocalizedStringKey) {
        self.systemImage = systemImage
        self.title = title
        self.detail = detail
    }

    var body: some View {
        HStack(alignment: .top, spacing: DesignTokens.Spacing.m) {
            IconBadge(systemImage: systemImage)
            VStack(alignment: .leading, spacing: DesignTokens.Spacing.xxs / 2) {
                Text(title)
                    .font(DesignTokens.Typography.rowTitle)
                    .foregroundStyle(DesignTokens.Colors.textPrimary)
                Text(detail)
                    .font(DesignTokens.Typography.rowDetail)
                    .foregroundStyle(DesignTokens.Colors.textSecondary)
            }
            Spacer(minLength: 0)
        }
        .accessibilityElement(children: .combine)
    }
}

/// A label and a value stacked, as the Open / High / Low figures on Stock detail.
struct StatTile: View {
    private let label: LocalizedStringKey
    private let value: String

    /// - Parameters:
    ///   - label: What the figure is.
    ///   - value: The formatted figure.
    init(_ label: LocalizedStringKey, value: String) {
        self.label = label
        self.value = value
    }

    var body: some View {
        VStack(alignment: .leading, spacing: DesignTokens.Spacing.xxs / 2) {
            Text(label)
                .font(DesignTokens.Typography.micro)
                .foregroundStyle(DesignTokens.Colors.textTertiary)
            Text(value)
                .font(DesignTokens.Typography.rowValue)
                .foregroundStyle(DesignTokens.Colors.textPrimary)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .accessibilityElement(children: .combine)
    }
}

#if DEBUG
private struct FeatureRowPreview: View {
    var body: some View {
        PreviewSurface {
            GlassCard {
                FeatureRow(systemImage: "bolt", title: "Real-time prices", detail: "Streaming trades while the app is open.")
                FeatureRow(systemImage: "moon", title: "Quiet hours", detail: "Mute everything outside the hours you choose.")
            }
            GlassCard {
                HStack { StatTile("Open", value: "$138.02"); StatTile("High", value: "$143.10"); StatTile("Low", value: "$137.55") }
            }
        }
    }
}

#Preview("Light") { FeatureRowPreview() }
#Preview("Dark") { FeatureRowPreview().preferredColorScheme(.dark) }
#Preview("Large text") { FeatureRowPreview().dynamicTypeSize(.accessibility3) }
#endif
