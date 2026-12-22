import SwiftUI

/// A small trend line with no axes. Decorative: rows state the change in words next to it.
struct SparklineView: View {
    private let values: [Double]
    private let color: Color

    /// - Parameters:
    ///   - values: Prices, oldest first. Fewer than two draws nothing.
    ///   - color: Line color, usually gain or loss.
    init(values: [Double], color: Color) {
        self.values = values
        self.color = color
    }

    var body: some View {
        Canvas { context, size in
            guard values.count > 1,
                  let low = values.min(),
                  let high = values.max() else { return }
            let span = max(high - low, .ulpOfOne)
            let stepX = size.width / CGFloat(values.count - 1)
            var path = Path()
            for (index, value) in values.enumerated() {
                let point = CGPoint(
                    x: CGFloat(index) * stepX,
                    y: size.height - CGFloat((value - low) / span) * size.height
                )
                index == 0 ? path.move(to: point) : path.addLine(to: point)
            }
            context.stroke(path, with: .color(color), style: StrokeStyle(lineWidth: 1.8, lineCap: .round, lineJoin: .round))
        }
        .frame(width: DesignTokens.Size.sparklineWidth, height: DesignTokens.Size.sparklineHeight)
        .accessibilityHidden(true)
    }
}

#if DEBUG
private struct SparklinePreview: View {
    var body: some View {
        PreviewSurface {
            HStack(spacing: DesignTokens.Spacing.xl) {
                SparklineView(values: [22, 20, 21, 17, 15, 16, 11, 8, 6].map { 30 - $0 }, color: DesignTokens.Colors.gain)
                SparklineView(values: [6, 8, 7, 11, 13, 12, 17, 20, 23].map { 30 - $0 }, color: DesignTokens.Colors.loss)
            }
        }
    }
}

#Preview("Light") { SparklinePreview() }
#Preview("Dark") { SparklinePreview().preferredColorScheme(.dark) }
#Preview("Large text") { SparklinePreview().dynamicTypeSize(.accessibility3) }
#endif
