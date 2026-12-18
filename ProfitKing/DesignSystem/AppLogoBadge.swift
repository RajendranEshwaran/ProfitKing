import SwiftUI

/// The app's mark: a trending-up glyph on the accent gradient. Decorative, so VoiceOver skips it.
struct AppLogoBadge: View {
    var size: CGFloat = DesignTokens.Size.logoBadge

    var body: some View {
        let shape = RoundedRectangle(cornerRadius: DesignTokens.Radius.card, style: .continuous)
        Image(systemName: "chart.line.uptrend.xyaxis")
            .font(.system(size: DesignTokens.Size.logoGlyph * size / DesignTokens.Size.logoBadge, weight: .semibold))
            .foregroundStyle(DesignTokens.Colors.onAccent)
            .frame(width: size, height: size)
            .background(DesignTokens.Colors.accentGradient, in: shape)
            .overlay { shape.strokeBorder(DesignTokens.Colors.glassBorder, lineWidth: DesignTokens.Border.hairline) }
            .shadow(DesignTokens.Shadows.glow)
            .accessibilityHidden(true)
    }
}

#Preview("Light") {
    AppLogoBadge()
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background { AppBackground() }
}

#Preview("Dark") {
    AppLogoBadge()
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background { AppBackground() }
        .preferredColorScheme(.dark)
}
