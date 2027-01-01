import SwiftUI

/// A glass segmented control. The selected segment fills with the accent color.
struct SegmentedPicker<Option: Hashable>: View {
    private let options: [Option]
    @Binding private var selection: Option
    private let label: (Option) -> String
    private let accessibilityLabel: LocalizedStringKey
    @State private var changeCount = 0

    /// - Parameters:
    ///   - accessibilityLabel: What the whole control chooses, as "Chart range".
    ///   - options: Segments, in order.
    ///   - selection: The chosen option.
    ///   - label: Text for each segment.
    init(
        _ accessibilityLabel: LocalizedStringKey,
        options: [Option],
        selection: Binding<Option>,
        label: @escaping (Option) -> String
    ) {
        self.accessibilityLabel = accessibilityLabel
        self.options = options
        self._selection = selection
        self.label = label
    }

    var body: some View {
        HStack(spacing: DesignTokens.Spacing.xxs) {
            ForEach(options, id: \.self) { option in
                segment(option)
            }
        }
        .padding(DesignTokens.Spacing.xxs)
        .glassSurface(cornerRadius: DesignTokens.Radius.control, showsShadow: false)
        .sensoryFeedback(.selection, trigger: changeCount)
        .accessibilityElement(children: .contain)
        .accessibilityLabel(Text(accessibilityLabel))
    }

    private func segment(_ option: Option) -> some View {
        let isSelected = option == selection
        return Button {
            guard option != selection else { return }
            selection = option
            changeCount += 1
        } label: {
            Text(label(option))
                .font(DesignTokens.Typography.chip)
                .lineLimit(1)
                .minimumScaleFactor(0.8)
                .foregroundStyle(isSelected ? DesignTokens.Colors.onAccent : DesignTokens.Colors.textSecondary)
                .frame(maxWidth: .infinity, minHeight: DesignTokens.Size.minTapTarget - DesignTokens.Spacing.s)
                .background {
                    if isSelected {
                        RoundedRectangle(cornerRadius: DesignTokens.Radius.control - DesignTokens.Spacing.xxs, style: .continuous)
                            .fill(DesignTokens.Colors.accent)
                    }
                }
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }
}

#if DEBUG
private struct SegmentedPickerPreview: View {
    @State private var range = ChartRange.day
    @State private var condition = AlertEditorViewModel.Kind.above

    var body: some View {
        PreviewSurface {
            SegmentedPicker("Chart range", options: ChartRange.allCases, selection: $range) { $0.label }
            SegmentedPicker("Condition", options: AlertEditorViewModel.Kind.allCases, selection: $condition) { $0.label }
        }
    }
}

#Preview("Light") { SegmentedPickerPreview() }
#Preview("Dark") { SegmentedPickerPreview().preferredColorScheme(.dark) }
#Preview("Large text") { SegmentedPickerPreview().dynamicTypeSize(.accessibility3) }
#endif
