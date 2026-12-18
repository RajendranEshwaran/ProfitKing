import SwiftUI

/// The full-screen backdrop: the theme background with four soft color blobs
/// that give the glass surfaces something to blur.
struct AppBackground: View {
    var body: some View {
        GeometryReader { proxy in
            let reach = hypot(proxy.size.width, proxy.size.height) * 0.4
            ZStack {
                DesignTokens.Colors.background
                blob(DesignTokens.Colors.backdropViolet, at: UnitPoint(x: 0.12, y: 0.06), reach: reach)
                blob(DesignTokens.Colors.backdropSky, at: UnitPoint(x: 0.96, y: 0.28), reach: reach)
                blob(DesignTokens.Colors.backdropPink, at: UnitPoint(x: 0.06, y: 0.72), reach: reach)
                blob(DesignTokens.Colors.backdropMint, at: UnitPoint(x: 0.92, y: 0.96), reach: reach)
            }
        }
        .ignoresSafeArea()
        .accessibilityHidden(true)
    }

    private func blob(_ color: Color, at center: UnitPoint, reach: CGFloat) -> some View {
        RadialGradient(colors: [color, .clear], center: center, startRadius: 0, endRadius: reach)
    }
}

#Preview("Light") {
    AppBackground()
}

#Preview("Dark") {
    AppBackground()
        .preferredColorScheme(.dark)
}
