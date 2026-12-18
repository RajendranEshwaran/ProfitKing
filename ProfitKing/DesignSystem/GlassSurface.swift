import SwiftUI

/// The frosted-glass look shared by cards, fields and secondary buttons:
/// `.ultraThinMaterial`, a light tint, a 1pt white border and a soft shadow.
struct GlassSurface: ViewModifier {
    var cornerRadius: CGFloat
    var showsShadow: Bool

    func body(content: Content) -> some View {
        let shape = RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
        content
            .background(DesignTokens.Colors.glassFill, in: shape)
            .background(.ultraThinMaterial, in: shape)
            .overlay {
                shape.strokeBorder(DesignTokens.Colors.glassBorder, lineWidth: DesignTokens.Border.hairline)
            }
            .shadow(showsShadow ? DesignTokens.Shadows.soft : DesignTokens.Shadows.none)
    }
}

extension View {
    /// Puts the view on a frosted-glass surface.
    /// - Parameters:
    ///   - cornerRadius: Corner radius of the surface.
    ///   - showsShadow: Whether the surface casts the soft shadow.
    func glassSurface(
        cornerRadius: CGFloat = DesignTokens.Radius.card,
        showsShadow: Bool = true
    ) -> some View {
        modifier(GlassSurface(cornerRadius: cornerRadius, showsShadow: showsShadow))
    }
}

#Preview("Light") {
    Text(verbatim: "Glass surface")
        .font(DesignTokens.Typography.body)
        .foregroundStyle(DesignTokens.Colors.textPrimary)
        .padding(DesignTokens.Spacing.xxl)
        .glassSurface()
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background { AppBackground() }
}

#Preview("Dark") {
    Text(verbatim: "Glass surface")
        .font(DesignTokens.Typography.body)
        .foregroundStyle(DesignTokens.Colors.textPrimary)
        .padding(DesignTokens.Spacing.xxl)
        .glassSurface()
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background { AppBackground() }
        .preferredColorScheme(.dark)
}
