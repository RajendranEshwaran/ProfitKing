import SwiftUI

/// An inline text button in the accent color, such as "Forgot password?".
/// Keeps the 44pt minimum tap height without adding visible padding.
struct TextLinkButtonStyle: ButtonStyle {
    /// Semibold instead of medium weight.
    var emphasis = false

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(emphasis ? DesignTokens.Typography.linkEmphasis : DesignTokens.Typography.link)
            .foregroundStyle(configuration.isPressed ? DesignTokens.Colors.accentPressed : DesignTokens.Colors.accent)
            .frame(minHeight: DesignTokens.Size.minTapTarget)
            .contentShape(Rectangle())
    }
}

private struct TextLinkButtonPreview: View {
    var body: some View {
        VStack(spacing: DesignTokens.Spacing.l) {
            Button("Forgot password?") {}.buttonStyle(TextLinkButtonStyle())
            Button("Create an account") {}.buttonStyle(TextLinkButtonStyle(emphasis: true))
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background { AppBackground() }
    }
}

#Preview("Light") { TextLinkButtonPreview() }
#Preview("Dark") { TextLinkButtonPreview().preferredColorScheme(.dark) }
#Preview("Large text") { TextLinkButtonPreview().dynamicTypeSize(.accessibility3) }
