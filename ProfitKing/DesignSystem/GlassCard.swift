import SwiftUI

/// A glass card with an optional heading row. The building block of dashboards and detail screens.
struct GlassCard<Content: View, Accessory: View>: View {
    private let title: LocalizedStringKey?
    private let padding: CGFloat
    private let accessory: Accessory
    private let content: Content

    /// - Parameters:
    ///   - title: Optional heading shown at the top left.
    ///   - padding: Inner padding.
    ///   - accessory: Optional view at the top right, such as a "See all" link.
    ///   - content: The card's body.
    init(
        _ title: LocalizedStringKey? = nil,
        padding: CGFloat = DesignTokens.Spacing.l,
        @ViewBuilder accessory: () -> Accessory,
        @ViewBuilder content: () -> Content
    ) {
        self.title = title
        self.padding = padding
        self.accessory = accessory()
        self.content = content()
    }

    private func heading(_ title: LocalizedStringKey) -> some View {
        Text(title)
            .font(DesignTokens.Typography.sectionTitle)
            .foregroundStyle(DesignTokens.Colors.textPrimary)
            .accessibilityAddTraits(.isHeader)
    }

    private var headingInset: CGFloat { max(0, DesignTokens.Spacing.l - padding) }

    var body: some View {
        VStack(alignment: .leading, spacing: DesignTokens.Spacing.m) {
            if let title {
                ViewThatFits(in: .horizontal) {
                    HStack(alignment: .firstTextBaseline) {
                        heading(title)
                        Spacer(minLength: DesignTokens.Spacing.s)
                        accessory
                    }
                    VStack(alignment: .leading, spacing: DesignTokens.Spacing.xxs) {
                        heading(title)
                        accessory
                    }
                }
                // With little or no padding (edge-to-edge rows), keep the heading inset anyway.
                .padding(.horizontal, headingInset)
                .padding(.top, headingInset)
            }
            content
        }
        .padding(padding)
        .frame(maxWidth: .infinity, alignment: .leading)
        .glassSurface(cornerRadius: DesignTokens.Radius.card)
    }
}

extension GlassCard where Accessory == EmptyView {
    /// A card with no top-right accessory.
    init(
        _ title: LocalizedStringKey? = nil,
        padding: CGFloat = DesignTokens.Spacing.l,
        @ViewBuilder content: () -> Content
    ) {
        self.init(title, padding: padding, accessory: { EmptyView() }, content: content)
    }
}

#if DEBUG
private struct GlassCardPreview: View {
    var body: some View {
        PreviewSurface {
            GlassCard("My stocks", accessory: {
                Text("Sort: % change").font(DesignTokens.Typography.caption)
                    .foregroundStyle(DesignTokens.Colors.textTertiary)
            }) {
                Text("Card content").foregroundStyle(DesignTokens.Colors.textSecondary)
            }
            GlassCard {
                Text("A card without a title").foregroundStyle(DesignTokens.Colors.textSecondary)
            }
        }
    }
}

#Preview("Light") { GlassCardPreview() }
#Preview("Dark") { GlassCardPreview().preferredColorScheme(.dark) }
#Preview("Large text") { GlassCardPreview().dynamicTypeSize(.accessibility3) }
#endif
