import SwiftUI

/// A thin progress bar, as used for "how close is this alert to firing".
struct MeterBar: View {
    private let fraction: Double
    private let tint: Color

    /// - Parameters:
    ///   - fraction: How full the bar is, from 0 to 1.
    ///   - tint: Fill color.
    init(fraction: Double, tint: Color = DesignTokens.Colors.accent) {
        self.fraction = min(max(fraction, 0), 1)
        self.tint = tint
    }

    var body: some View {
        GeometryReader { proxy in
            ZStack(alignment: .leading) {
                Capsule().fill(DesignTokens.Colors.track)
                Capsule().fill(tint).frame(width: proxy.size.width * fraction)
            }
        }
        .frame(height: DesignTokens.Size.meterHeight)
        .accessibilityHidden(true)
    }
}

#if DEBUG
private struct MeterBarPreview: View {
    var body: some View {
        PreviewSurface {
            MeterBar(fraction: 0.92)
            MeterBar(fraction: 0.4, tint: DesignTokens.Colors.inactive)
            MeterBar(fraction: 0)
        }
    }
}

#Preview("Light") { MeterBarPreview() }
#Preview("Dark") { MeterBarPreview().preferredColorScheme(.dark) }
#Preview("Large text") { MeterBarPreview().dynamicTypeSize(.accessibility3) }
#endif
