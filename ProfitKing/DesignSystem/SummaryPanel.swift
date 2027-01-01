import SwiftUI

/// An accent-tinted panel that lists labelled values, with controls below. Sits inside a `GlassCard`.
struct SummaryPanel<Footer: View>: View {
    private let title: LocalizedStringKey
    private let rows: [(label: String, value: String)]
    private let footer: Footer

    /// - Parameters:
    ///   - title: Heading, shown in capitals.
    ///   - rows: Labels and values, in order. Labels must be unique.
    ///   - footer: Controls under the rows.
    init(_ title: LocalizedStringKey, rows: [(label: String, value: String)], @ViewBuilder footer: () -> Footer) {
        self.title = title
        self.rows = rows
        self.footer = footer()
    }

    var body: some View {
        let shape = RoundedRectangle(cornerRadius: DesignTokens.Radius.card, style: .continuous)
        VStack(alignment: .leading, spacing: DesignTokens.Spacing.s) {
            Text(title)
                .font(DesignTokens.Typography.chip)
                .textCase(.uppercase)
                .foregroundStyle(DesignTokens.Colors.accent)
                .accessibilityAddTraits(.isHeader)
            VStack(spacing: 0) {
                ForEach(rows, id: \.label) { row in
                    rowView(row.label, row.value)
                    if row.label != rows.last?.label {
                        Rectangle()
                            .fill(DesignTokens.Colors.divider)
                            .frame(height: DesignTokens.Border.hairline)
                    }
                }
            }
            footer
        }
        .padding(DesignTokens.Spacing.m)
        .background(DesignTokens.Colors.accentSoft.opacity(DesignTokens.Opacity.panelFill), in: shape)
        .overlay {
            shape.strokeBorder(DesignTokens.Colors.accent.opacity(DesignTokens.Opacity.panelBorder),
                               lineWidth: DesignTokens.Border.hairline)
        }
    }

    private func rowView(_ label: String, _ value: String) -> some View {
        ViewThatFits(in: .horizontal) {
            HStack {
                labelText(label)
                Spacer(minLength: DesignTokens.Spacing.m)
                valueText(value)
            }
            VStack(alignment: .leading, spacing: DesignTokens.Spacing.xxs) {
                labelText(label)
                valueText(value)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .padding(.vertical, DesignTokens.Spacing.sm)
        .accessibilityElement(children: .combine)
    }

    private func labelText(_ label: String) -> some View {
        Text(label)
            .font(DesignTokens.Typography.body)
            .foregroundStyle(DesignTokens.Colors.textSecondary)
    }

    private func valueText(_ value: String) -> some View {
        Text(value)
            .font(DesignTokens.Typography.rowTitle)
            .foregroundStyle(DesignTokens.Colors.textPrimary)
    }
}

#if DEBUG
private struct SummaryPanelPreview: View {
    var body: some View {
        PreviewSurface {
            SummaryPanel("Here's the alert I understood", rows: [
                ("Stock", "NVDA"), ("Condition", "Drops 5%"), ("Active", "Until Feb 23 earnings report"),
            ]) {
                PrimaryButton("Add alert") {}
            }
        }
    }
}

#Preview("Light") { SummaryPanelPreview() }
#Preview("Dark") { SummaryPanelPreview().preferredColorScheme(.dark) }
#Preview("Large text") { SummaryPanelPreview().dynamicTypeSize(.accessibility3) }
#endif
