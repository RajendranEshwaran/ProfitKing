import SwiftUI

/// A glass panel of rows with hairline dividers between them, like a grouped list section.
struct GlassRowGroup<Content: View>: View {
    private let title: LocalizedStringKey?
    private let content: Content

    /// - Parameters:
    ///   - title: Optional heading above the panel.
    ///   - content: The rows. Dividers are added between them.
    init(_ title: LocalizedStringKey? = nil, @ViewBuilder content: () -> Content) {
        self.title = title
        self.content = content()
    }

    var body: some View {
        VStack(alignment: .leading, spacing: DesignTokens.Spacing.s) {
            if let title {
                Text(title)
                    .font(DesignTokens.Typography.sectionTitle)
                    .foregroundStyle(DesignTokens.Colors.textPrimary)
                    .accessibilityAddTraits(.isHeader)
                    .padding(.leading, DesignTokens.Spacing.xxs)
            }
            VStack(spacing: 0) {
                Group(subviews: content) { rows in
                    ForEach(rows) { row in
                        row
                        if row.id != rows.last?.id {
                            Rectangle()
                                .fill(DesignTokens.Colors.divider)
                                .frame(height: DesignTokens.Border.hairline)
                                .padding(.leading, DesignTokens.Spacing.l)
                        }
                    }
                }
            }
            .glassSurface(cornerRadius: DesignTokens.Radius.card)
        }
    }
}

/// A row with a title, optional subtitle and a trailing value. Pass an action to make it tappable.
struct InfoRow: View {
    private let title: LocalizedStringKey
    private let subtitle: String?
    private let value: String?
    private let valueColor: Color
    private let showsChevron: Bool
    private let action: (() -> Void)?

    /// - Parameters:
    ///   - title: Row label.
    ///   - subtitle: Smaller line under the title.
    ///   - value: Trailing text, as "30 days".
    ///   - valueColor: Color of the trailing text.
    ///   - showsChevron: Adds a › after the value. Implied when `action` is set.
    ///   - action: Runs on tap.
    init(
        _ title: LocalizedStringKey,
        subtitle: String? = nil,
        value: String? = nil,
        valueColor: Color = DesignTokens.Colors.textSecondary,
        showsChevron: Bool = false,
        action: (() -> Void)? = nil
    ) {
        self.title = title
        self.subtitle = subtitle
        self.value = value
        self.valueColor = valueColor
        self.showsChevron = showsChevron || action != nil
        self.action = action
    }

    var body: some View {
        if let action {
            Button(action: action) { content }
                .buttonStyle(.plain)
        } else {
            content
        }
    }

    private var content: some View {
        HStack(spacing: DesignTokens.Spacing.m) {
            VStack(alignment: .leading, spacing: DesignTokens.Spacing.xxs / 2) {
                Text(title)
                    .font(DesignTokens.Typography.rowTitle)
                    .foregroundStyle(DesignTokens.Colors.textPrimary)
                if let subtitle {
                    Text(subtitle)
                        .font(DesignTokens.Typography.rowDetail)
                        .foregroundStyle(DesignTokens.Colors.textSecondary)
                }
            }
            Spacer(minLength: DesignTokens.Spacing.s)
            if let value {
                Text(value)
                    .font(DesignTokens.Typography.rowDetail)
                    .foregroundStyle(valueColor)
                    .multilineTextAlignment(.trailing)
            }
            if showsChevron {
                Image(systemName: "chevron.right")
                    .font(DesignTokens.Typography.micro)
                    .foregroundStyle(DesignTokens.Colors.textTertiary)
                    .accessibilityHidden(true)
            }
        }
        .padding(.horizontal, DesignTokens.Spacing.l)
        .padding(.vertical, DesignTokens.Spacing.s)
        .frame(minHeight: DesignTokens.Size.minTapTarget + DesignTokens.Spacing.s)
        .contentShape(Rectangle())
        .accessibilityElement(children: .combine)
    }
}

/// A row with a title and a switch.
struct ToggleRow: View {
    private let title: LocalizedStringKey
    private let subtitle: String?
    @Binding private var isOn: Bool

    /// - Parameters:
    ///   - title: Row label; also the switch's VoiceOver label.
    ///   - subtitle: Smaller line under the title.
    ///   - isOn: The switch state.
    init(_ title: LocalizedStringKey, subtitle: String? = nil, isOn: Binding<Bool>) {
        self.title = title
        self.subtitle = subtitle
        self._isOn = isOn
    }

    var body: some View {
        Toggle(isOn: $isOn) {
            VStack(alignment: .leading, spacing: DesignTokens.Spacing.xxs / 2) {
                Text(title)
                    .font(DesignTokens.Typography.rowTitle)
                    .foregroundStyle(DesignTokens.Colors.textPrimary)
                if let subtitle {
                    Text(subtitle)
                        .font(DesignTokens.Typography.rowDetail)
                        .foregroundStyle(DesignTokens.Colors.textSecondary)
                }
            }
        }
        .tint(DesignTokens.Colors.gain)
        .sensoryFeedback(.selection, trigger: isOn)
        .padding(.horizontal, DesignTokens.Spacing.l)
        .padding(.vertical, DesignTokens.Spacing.s)
        .frame(minHeight: DesignTokens.Size.minTapTarget + DesignTokens.Spacing.s)
    }
}

/// A row in a single-choice list, with a checkmark on the selected one.
struct SelectableRow: View {
    private let title: String
    private let isSelected: Bool
    private let action: () -> Void

    /// - Parameters:
    ///   - title: Row label.
    ///   - isSelected: Shows the checkmark.
    ///   - action: Runs on tap.
    init(_ title: String, isSelected: Bool, action: @escaping () -> Void) {
        self.title = title
        self.isSelected = isSelected
        self.action = action
    }

    var body: some View {
        Button(action: action) {
            HStack {
                Text(title)
                    .font(DesignTokens.Typography.rowTitle)
                    .foregroundStyle(DesignTokens.Colors.textPrimary)
                Spacer(minLength: DesignTokens.Spacing.s)
                if isSelected {
                    Image(systemName: "checkmark")
                        .font(DesignTokens.Typography.rowTitle)
                        .foregroundStyle(DesignTokens.Colors.accent)
                        .accessibilityHidden(true)
                }
            }
            .padding(.horizontal, DesignTokens.Spacing.l)
            .frame(minHeight: DesignTokens.Size.minTapTarget + DesignTokens.Spacing.s)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .sensoryFeedback(.selection, trigger: isSelected)
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }
}

#if DEBUG
private struct GlassRowsPreview: View {
    @State private var muted = true
    @State private var choice = AlertRepeat.oncePerDay

    var body: some View {
        PreviewSurface {
            GlassRowGroup("Notifications") {
                InfoRow("Allow notifications", value: "On", valueColor: DesignTokens.Colors.gain)
                InfoRow("Quiet hours", value: "9:00 PM – 7:00 AM") {}
                ToggleRow("Mute on weekends", isOn: $muted)
            }
            GlassRowGroup("Repeat") {
                ForEach(AlertRepeat.allCases, id: \.self) { option in
                    SelectableRow(option.optionLabel, isSelected: option == choice) { choice = option }
                }
            }
        }
    }
}

#Preview("Light") { GlassRowsPreview() }
#Preview("Dark") { GlassRowsPreview().preferredColorScheme(.dark) }
#Preview("Large text") { GlassRowsPreview().dynamicTypeSize(.accessibility3) }
#endif
