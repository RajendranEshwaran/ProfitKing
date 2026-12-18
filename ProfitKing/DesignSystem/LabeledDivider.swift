import SwiftUI

/// A hairline divider with a short label in the middle, such as "or".
struct LabeledDivider: View {
    private let title: LocalizedStringKey

    /// - Parameter title: The label shown between the two lines.
    init(_ title: LocalizedStringKey) {
        self.title = title
    }

    var body: some View {
        HStack(spacing: DesignTokens.Spacing.m) {
            line
            Text(title)
                .font(DesignTokens.Typography.caption)
                .foregroundStyle(DesignTokens.Colors.textTertiary)
            line
        }
    }

    private var line: some View {
        Rectangle()
            .fill(DesignTokens.Colors.divider)
            .frame(height: DesignTokens.Border.hairline)
            .accessibilityHidden(true)
    }
}

private struct LabeledDividerPreview: View {
    var body: some View {
        LabeledDivider("or")
            .padding(DesignTokens.Spacing.xxl)
            .frame(maxHeight: .infinity)
            .background { AppBackground() }
    }
}

#Preview("Light") { LabeledDividerPreview() }
#Preview("Dark") { LabeledDividerPreview().preferredColorScheme(.dark) }
#Preview("Large text") { LabeledDividerPreview().dynamicTypeSize(.accessibility3) }
