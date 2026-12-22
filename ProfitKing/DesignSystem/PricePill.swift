import SwiftUI

/// A percent change in a tinted capsule: green for gains, red for losses.
/// The sign and an arrow carry the meaning too, so it never relies on color alone.
struct PricePill: View {
    private let percent: Double

    /// - Parameter percent: Change in percent units (3.42 means +3.42%).
    init(percent: Double) {
        self.percent = percent
    }

    private var isUp: Bool { percent >= 0 }

    var body: some View {
        Text(PriceFormat.percent(percent))
            .font(DesignTokens.Typography.numeric)
            .foregroundStyle(isUp ? DesignTokens.Colors.gain : DesignTokens.Colors.loss)
            .padding(.horizontal, DesignTokens.Spacing.s)
            .padding(.vertical, DesignTokens.Spacing.xxs)
            .background(isUp ? DesignTokens.Colors.gainSoft : DesignTokens.Colors.lossSoft, in: Capsule())
            .accessibilityLabel(isUp ? Text("Up \(PriceFormat.unsignedPercent(abs(percent), fractionDigits: 2))")
                                     : Text("Down \(PriceFormat.unsignedPercent(abs(percent), fractionDigits: 2))"))
    }
}

#if DEBUG
private struct PricePillPreview: View {
    var body: some View {
        PreviewSurface {
            HStack {
                PricePill(percent: 3.42)
                PricePill(percent: -1.21)
                PricePill(percent: 0)
            }
        }
    }
}

#Preview("Light") { PricePillPreview() }
#Preview("Dark") { PricePillPreview().preferredColorScheme(.dark) }
#Preview("Large text") { PricePillPreview().dynamicTypeSize(.accessibility3) }
#endif
