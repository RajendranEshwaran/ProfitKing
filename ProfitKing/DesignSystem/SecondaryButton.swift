import SwiftUI

/// A secondary action: a glass button, or a solid high-contrast one.
struct SecondaryButtonStyle: ButtonStyle {
    enum Variant {
        /// Frosted glass with the soft shadow.
        case glass
        /// Solid dark fill (light in dark mode), as Continue with Apple uses.
        case inverse
    }

    var variant: Variant = .glass
    @Environment(\.isEnabled) private var isEnabled
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    func makeBody(configuration: Configuration) -> some View {
        styled(
            configuration.label
                .font(DesignTokens.Typography.secondaryButton)
                .padding(.horizontal, DesignTokens.Spacing.l)
                .frame(maxWidth: .infinity, minHeight: DesignTokens.Size.secondaryButtonHeight)
        )
        .opacity(isEnabled ? 1 : DesignTokens.Motion.disabledOpacity)
        .scaleEffect(configuration.isPressed && !reduceMotion ? DesignTokens.Motion.pressedScale : 1)
        .animation(DesignTokens.Motion.press, value: configuration.isPressed)
    }

    @ViewBuilder
    private func styled(_ label: some View) -> some View {
        switch variant {
        case .glass:
            label
                .foregroundStyle(DesignTokens.Colors.textPrimary)
                .glassSurface(cornerRadius: DesignTokens.Radius.card)
        case .inverse:
            label
                .foregroundStyle(DesignTokens.Colors.inverseText)
                .background(
                    DesignTokens.Colors.inverseFill,
                    in: RoundedRectangle(cornerRadius: DesignTokens.Radius.card, style: .continuous)
                )
        }
    }
}

/// A secondary action with an optional leading SF Symbol, haptic feedback and a loading state.
struct SecondaryButton: View {
    private let title: LocalizedStringKey
    private let systemImage: String?
    private let variant: SecondaryButtonStyle.Variant
    private let isLoading: Bool
    private let action: () -> Void
    @State private var tapCount = 0

    /// - Parameters:
    ///   - title: The button's label.
    ///   - systemImage: Optional SF Symbol shown before the title. Decorative only.
    ///   - variant: Glass (default) or inverse.
    ///   - isLoading: Shows a spinner in place of the label and ignores taps.
    ///   - action: Runs on tap.
    init(
        _ title: LocalizedStringKey,
        systemImage: String? = nil,
        variant: SecondaryButtonStyle.Variant = .glass,
        isLoading: Bool = false,
        action: @escaping () -> Void
    ) {
        self.title = title
        self.systemImage = systemImage
        self.variant = variant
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
                    ProgressView()
                }
            }
        }
        .buttonStyle(SecondaryButtonStyle(variant: variant))
        .allowsHitTesting(!isLoading)
        .sensoryFeedback(.impact(weight: .light), trigger: tapCount)
        .accessibilityLabel(Text(title))
        .accessibilityValue(isLoading ? Text("Loading") : Text(verbatim: ""))
    }
}

private struct SecondaryButtonPreview: View {
    var body: some View {
        VStack(spacing: DesignTokens.Spacing.l) {
            SecondaryButton("Log in with Face ID", systemImage: "faceid") {}
            SecondaryButton("Continue with Apple", systemImage: "apple.logo", variant: .inverse) {}
            SecondaryButton("Continue with Google", isLoading: true) {}
            SecondaryButton("Disabled") {}.disabled(true)
        }
        .padding(DesignTokens.Spacing.xxl)
        .frame(maxHeight: .infinity)
        .background { AppBackground() }
    }
}

#Preview("Light") { SecondaryButtonPreview() }
#Preview("Dark") { SecondaryButtonPreview().preferredColorScheme(.dark) }
#Preview("Large text") { SecondaryButtonPreview().dynamicTypeSize(.accessibility3) }
