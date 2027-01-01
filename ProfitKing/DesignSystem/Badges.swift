import SwiftUI

/// An SF Symbol on a soft tinted square, as used in Activity and Onboarding.
struct IconBadge: View {
    private let systemImage: String
    private let foreground: Color
    private let background: Color
    /// Grows with Dynamic Type so the symbol never spills out of its square.
    @ScaledMetric(relativeTo: .callout) private var side = DesignTokens.Size.iconBadge

    /// - Parameters:
    ///   - systemImage: SF Symbol name.
    ///   - foreground: Symbol color.
    ///   - background: Square fill.
    init(
        systemImage: String,
        foreground: Color = DesignTokens.Colors.accent,
        background: Color = DesignTokens.Colors.accentSoft
    ) {
        self.systemImage = systemImage
        self.foreground = foreground
        self.background = background
    }

    var body: some View {
        Image(systemName: systemImage)
            .font(DesignTokens.Typography.rowTitle)
            .foregroundStyle(foreground)
            .frame(width: side, height: side)
            .background(background, in: RoundedRectangle(cornerRadius: DesignTokens.Radius.control, style: .continuous))
            .accessibilityHidden(true)
    }
}

/// A ticker's first letters on an accent square, standing in for a company logo.
struct SymbolAvatar: View {
    private let symbol: String
    @ScaledMetric(relativeTo: .footnote) private var side = DesignTokens.Size.avatar

    /// - Parameter symbol: The ticker, as "NVDA".
    init(symbol: String) {
        self.symbol = symbol
    }

    var body: some View {
        Text(String(symbol.prefix(2)))
            .font(DesignTokens.Typography.chip)
            .foregroundStyle(DesignTokens.Colors.accent)
            .frame(width: side, height: side)
            .background(DesignTokens.Colors.accentSoft, in: RoundedRectangle(cornerRadius: DesignTokens.Radius.control, style: .continuous))
            .accessibilityHidden(true)
    }
}

/// A colored dot with a short status label, as "Market open" or "Connected".
struct StatusLabel: View {
    private let text: String
    private let isActive: Bool

    /// - Parameters:
    ///   - text: The status, in words.
    ///   - isActive: Green dot when true, grey when false.
    init(_ text: String, isActive: Bool) {
        self.text = text
        self.isActive = isActive
    }

    var body: some View {
        HStack(spacing: DesignTokens.Spacing.xs) {
            Circle()
                .fill(isActive ? DesignTokens.Colors.gain : DesignTokens.Colors.inactive)
                .frame(width: DesignTokens.Size.statusDot, height: DesignTokens.Size.statusDot)
                .accessibilityHidden(true)
            Text(text)
                .font(DesignTokens.Typography.rowDetail)
                .foregroundStyle(DesignTokens.Colors.textSecondary)
        }
    }
}

/// A small accent capsule naming a property of a card, as "AI · on-device".
struct TagLabel: View {
    private let title: LocalizedStringKey
    private let systemImage: String

    /// - Parameters:
    ///   - title: Tag text.
    ///   - systemImage: SF Symbol shown before it. Decorative only.
    init(_ title: LocalizedStringKey, systemImage: String) {
        self.title = title
        self.systemImage = systemImage
    }

    var body: some View {
        HStack(spacing: DesignTokens.Spacing.xxs) {
            Image(systemName: systemImage).accessibilityHidden(true)
            Text(title)
        }
        .font(DesignTokens.Typography.micro)
        .foregroundStyle(DesignTokens.Colors.accent)
        .padding(.horizontal, DesignTokens.Spacing.s)
        .padding(.vertical, DesignTokens.Spacing.xxs)
        .background(DesignTokens.Colors.accentSoft, in: Capsule())
    }
}

/// A small accent dot marking something unread.
struct UnreadDot: View {
    var body: some View {
        Circle()
            .fill(DesignTokens.Colors.accent)
            .frame(width: DesignTokens.Size.statusDot, height: DesignTokens.Size.statusDot)
            .accessibilityLabel(Text("Unread"))
    }
}

/// A capsule button for a quick pick, as a recent search.
struct ChipButton: View {
    private let title: String
    private let action: () -> Void

    /// - Parameters:
    ///   - title: Chip text.
    ///   - action: Runs on tap.
    init(_ title: String, action: @escaping () -> Void) {
        self.title = title
        self.action = action
    }

    var body: some View {
        Button(action: action) {
            Text(title)
                .font(DesignTokens.Typography.chip)
                .foregroundStyle(DesignTokens.Colors.textPrimary)
                .padding(.horizontal, DesignTokens.Spacing.ml)
                .frame(minHeight: DesignTokens.Size.minTapTarget - DesignTokens.Spacing.s)
                .glassSurface(cornerRadius: DesignTokens.Size.minTapTarget, showsShadow: false)
                .frame(minHeight: DesignTokens.Size.minTapTarget)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }
}

#if DEBUG
private struct BadgesPreview: View {
    var body: some View {
        PreviewSurface {
            HStack(spacing: DesignTokens.Spacing.m) {
                IconBadge(systemImage: "arrow.up.right", foreground: DesignTokens.Colors.gain, background: DesignTokens.Colors.gainSoft)
                IconBadge(systemImage: "arrow.down.right", foreground: DesignTokens.Colors.loss, background: DesignTokens.Colors.lossSoft)
                IconBadge(systemImage: "waveform.path.ecg")
                SymbolAvatar(symbol: "NVDA")
                UnreadDot()
            }
            StatusLabel("Market open · closes 4:00 PM ET", isActive: true)
            StatusLabel("Market closed", isActive: false)
            TagLabel("AI · on-device", systemImage: "sparkle")
            HStack { ChipButton("AMD") {}; ChipButton("PLTR") {} }
        }
    }
}

#Preview("Light") { BadgesPreview() }
#Preview("Dark") { BadgesPreview().preferredColorScheme(.dark) }
#Preview("Large text") { BadgesPreview().dynamicTypeSize(.accessibility3) }
#endif
