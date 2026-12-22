import SwiftUI

/// Four segments that fill as a password gets stronger, with a short message.
struct StrengthMeter: View {
    private let filledSegments: Int
    private let message: String
    private let tint: Color

    /// - Parameters:
    ///   - filledSegments: How many of the four segments to fill.
    ///   - message: Advice shown under the segments.
    ///   - tint: Fill color of the filled segments.
    init(filledSegments: Int, message: String, tint: Color) {
        self.filledSegments = filledSegments
        self.message = message
        self.tint = tint
    }

    var body: some View {
        VStack(alignment: .leading, spacing: DesignTokens.Spacing.xs) {
            HStack(spacing: DesignTokens.Spacing.xxs) {
                ForEach(0..<4, id: \.self) { index in
                    Capsule()
                        .fill(index < filledSegments ? tint : DesignTokens.Colors.track)
                        .frame(height: DesignTokens.Size.strengthSegmentHeight)
                }
            }
            .accessibilityHidden(true)
            Text(message)
                .font(DesignTokens.Typography.rowDetail)
                .foregroundStyle(DesignTokens.Colors.textSecondary)
        }
        .accessibilityElement(children: .combine)
        .accessibilityLabel(Text("Password strength"))
        .accessibilityValue(Text(message))
    }
}

#if DEBUG
private struct StrengthMeterPreview: View {
    var body: some View {
        PreviewSurface {
            StrengthMeter(filledSegments: 1, message: "Weak", tint: DesignTokens.Colors.loss)
            StrengthMeter(filledSegments: 3, message: "Good · add a symbol to max it out", tint: DesignTokens.Colors.gain)
        }
    }
}

#Preview("Light") { StrengthMeterPreview() }
#Preview("Dark") { StrengthMeterPreview().preferredColorScheme(.dark) }
#Preview("Large text") { StrengthMeterPreview().dynamicTypeSize(.accessibility3) }
#endif
