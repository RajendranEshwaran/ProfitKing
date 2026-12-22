import SwiftUI

/// Gradient fill, glow shadow and a press-down scale. Use it for the one main action on a screen.
struct PrimaryButtonStyle: ButtonStyle {
    @Environment(\.isEnabled) private var isEnabled
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(DesignTokens.Typography.primaryButton)
            .foregroundStyle(DesignTokens.Colors.onAccent)
            .padding(.horizontal, DesignTokens.Spacing.l)
            .frame(maxWidth: .infinity, minHeight: DesignTokens.Size.primaryButtonHeight)
            .background(
                DesignTokens.Colors.accentGradient,
                in: RoundedRectangle(cornerRadius: DesignTokens.Radius.card, style: .continuous)
            )
            .shadow(isEnabled ? DesignTokens.Shadows.glow : DesignTokens.Shadows.none)
            .opacity(isEnabled ? 1 : DesignTokens.Motion.disabledOpacity)
            .scaleEffect(configuration.isPressed && !reduceMotion ? DesignTokens.Motion.pressedScale : 1)
            .animation(DesignTokens.Motion.press, value: configuration.isPressed)
    }
}

/// The screen's main call to action, with haptic feedback and a loading state.
struct PrimaryButton: View {
    private let title: LocalizedStringKey
    private let systemImage: String?
    private let isLoading: Bool
    private let action: () -> Void
    @State private var tapCount = 0

    /// - Parameters:
    ///   - title: The button's label.
    ///   - systemImage: Optional SF Symbol shown before the title. Decorative only.
    ///   - isLoading: Shows a spinner in place of the label and ignores taps.
    ///   - action: Runs on tap.
    init(_ title: LocalizedStringKey, systemImage: String? = nil, isLoading: Bool = false, action: @escaping () -> Void) {
        self.title = title
        self.systemImage = systemImage
        self.isLoading = isLoading
        self.action = action
    }

    var body: some View {
        Button {
            tapCount += 1
            action()
        } label: {
            ZStack {
                HStack(spacing: DesignTokens.Spacing.s) {
                    if let systemImage {
                        Image(systemName: systemImage).accessibilityHidden(true)
                    }
                    Text(title)
                }
                .opacity(isLoading ? 0 : 1)
                if isLoading {
                    ProgressView().tint(DesignTokens.Colors.onAccent)
                }
            }
        }
        .buttonStyle(PrimaryButtonStyle())
        .allowsHitTesting(!isLoading)
        .sensoryFeedback(.impact(weight: .medium), trigger: tapCount)
        .accessibilityLabel(Text(title))
        .accessibilityValue(isLoading ? Text("Loading") : Text(verbatim: ""))
    }
}

private struct PrimaryButtonPreview: View {
    var body: some View {
        VStack(spacing: DesignTokens.Spacing.l) {
            PrimaryButton("Log in") {}
            PrimaryButton("Log in", isLoading: true) {}
            PrimaryButton("Log in") {}.disabled(true)
        }
        .padding(DesignTokens.Spacing.xxl)
        .frame(maxHeight: .infinity)
        .background { AppBackground() }
    }
}

#Preview("Light") { PrimaryButtonPreview() }
#Preview("Dark") { PrimaryButtonPreview().preferredColorScheme(.dark) }
#Preview("Large text") { PrimaryButtonPreview().dynamicTypeSize(.accessibility3) }
