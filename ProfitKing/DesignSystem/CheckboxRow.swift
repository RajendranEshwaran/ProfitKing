import SwiftUI

/// A checkbox with a wrapping label, as the Terms agreement on Sign up.
struct CheckboxRow: View {
    private let label: LocalizedStringKey
    @Binding private var isOn: Bool

    /// - Parameters:
    ///   - label: Text beside the box.
    ///   - isOn: Whether the box is checked.
    init(_ label: LocalizedStringKey, isOn: Binding<Bool>) {
        self.label = label
        self._isOn = isOn
    }

    var body: some View {
        Button {
            isOn.toggle()
        } label: {
            HStack(alignment: .top, spacing: DesignTokens.Spacing.m) {
                RoundedRectangle(cornerRadius: DesignTokens.Spacing.xs, style: .continuous)
                    .fill(isOn ? DesignTokens.Colors.accent : Color.clear)
                    .strokeBorder(isOn ? DesignTokens.Colors.accent : DesignTokens.Colors.textTertiary, lineWidth: 1.5)
                    .overlay {
                        if isOn {
                            Image(systemName: "checkmark")
                                .font(DesignTokens.Typography.micro.weight(.bold))
                                .foregroundStyle(DesignTokens.Colors.onAccent)
                        }
                    }
                    .frame(width: DesignTokens.Size.checkbox, height: DesignTokens.Size.checkbox)
                Text(label)
                    .font(DesignTokens.Typography.rowDetail)
                    .foregroundStyle(DesignTokens.Colors.textSecondary)
                    .multilineTextAlignment(.leading)
                    .frame(maxWidth: .infinity, alignment: .leading)
            }
            .frame(minHeight: DesignTokens.Size.minTapTarget)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .sensoryFeedback(.selection, trigger: isOn)
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(.isToggle)
        .accessibilityValue(isOn ? Text("Checked") : Text("Not checked"))
    }
}

#if DEBUG
private struct CheckboxRowPreview: View {
    @State private var agreed = false

    var body: some View {
        PreviewSurface {
            CheckboxRow("I agree to the Terms of Service and Privacy Policy.", isOn: $agreed)
        }
    }
}

#Preview("Light") { CheckboxRowPreview() }
#Preview("Dark") { CheckboxRowPreview().preferredColorScheme(.dark) }
#Preview("Large text") { CheckboxRowPreview().dynamicTypeSize(.accessibility3) }
#endif
