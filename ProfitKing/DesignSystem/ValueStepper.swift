import SwiftUI

/// A large value between − and + buttons, as the alert editor's target price.
/// VoiceOver users adjust it by swiping up or down.
struct ValueStepper: View {
    private let valueText: String
    private let accessibilityLabel: LocalizedStringKey
    private let onDecrement: () -> Void
    private let onIncrement: () -> Void
    @State private var changeCount = 0

    /// - Parameters:
    ///   - accessibilityLabel: What the value is, as "Target price".
    ///   - valueText: The formatted value.
    ///   - onDecrement: Lowers the value one step.
    ///   - onIncrement: Raises the value one step.
    init(
        _ accessibilityLabel: LocalizedStringKey,
        valueText: String,
        onDecrement: @escaping () -> Void,
        onIncrement: @escaping () -> Void
    ) {
        self.accessibilityLabel = accessibilityLabel
        self.valueText = valueText
        self.onDecrement = onDecrement
        self.onIncrement = onIncrement
    }

    var body: some View {
        HStack(spacing: DesignTokens.Spacing.m) {
            stepButton(systemImage: "minus", label: "Decrease") { onDecrement() }
            Text(valueText)
                .font(DesignTokens.Typography.priceHero)
                .foregroundStyle(DesignTokens.Colors.textPrimary)
                .lineLimit(1)
                .minimumScaleFactor(0.6)
                .frame(maxWidth: .infinity)
                .contentTransition(.numericText())
            stepButton(systemImage: "plus", label: "Increase") { onIncrement() }
        }
        .padding(DesignTokens.Spacing.s)
        .glassSurface(cornerRadius: DesignTokens.Radius.card, showsShadow: false)
        .sensoryFeedback(.selection, trigger: changeCount)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text(accessibilityLabel))
        .accessibilityValue(Text(valueText))
        .accessibilityAdjustableAction { direction in
            switch direction {
            case .increment: onIncrement()
            case .decrement: onDecrement()
            @unknown default: break
            }
        }
    }

    private func stepButton(systemImage: String, label: LocalizedStringKey, action: @escaping () -> Void) -> some View {
        Button {
            changeCount += 1
            action()
        } label: {
            Image(systemName: systemImage)
                .font(DesignTokens.Typography.sectionTitle)
                .foregroundStyle(DesignTokens.Colors.accent)
                .frame(width: DesignTokens.Size.minTapTarget, height: DesignTokens.Size.minTapTarget)
                .background(DesignTokens.Colors.accentSoft, in: RoundedRectangle(cornerRadius: DesignTokens.Radius.control, style: .continuous))
        }
        .buttonStyle(.plain)
        .buttonRepeatBehavior(.enabled)
        .accessibilityLabel(Text(label))
    }
}

#if DEBUG
private struct ValueStepperPreview: View {
    @State private var value = 145.0

    var body: some View {
        PreviewSurface {
            ValueStepper("Target price", valueText: PriceFormat.price(value),
                         onDecrement: { value -= 0.5 }, onIncrement: { value += 0.5 })
        }
    }
}

#Preview("Light") { ValueStepperPreview() }
#Preview("Dark") { ValueStepperPreview().preferredColorScheme(.dark) }
#Preview("Large text") { ValueStepperPreview().dynamicTypeSize(.accessibility3) }
#endif
