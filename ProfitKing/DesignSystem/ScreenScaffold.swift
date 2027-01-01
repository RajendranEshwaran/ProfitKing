import SwiftUI

/// The frame of a tab screen: large title with an optional trailing control,
/// scrolling content capped to a readable width on iPad, over the app backdrop.
struct ScreenScaffold<Content: View, Trailing: View>: View {
    private let title: LocalizedStringKey
    private let trailing: Trailing
    private let content: Content

    /// - Parameters:
    ///   - title: Screen title, as "Watchlist".
    ///   - trailing: Control beside the title, such as an add button.
    ///   - content: The screen's sections.
    init(
        _ title: LocalizedStringKey,
        @ViewBuilder trailing: () -> Trailing,
        @ViewBuilder content: () -> Content
    ) {
        self.title = title
        self.trailing = trailing()
        self.content = content()
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: DesignTokens.Spacing.l) {
                HStack(alignment: .center) {
                    Text(title)
                        .font(DesignTokens.Typography.largeTitle)
                        .foregroundStyle(DesignTokens.Colors.textPrimary)
                        .accessibilityAddTraits(.isHeader)
                    Spacer(minLength: DesignTokens.Spacing.s)
                    trailing
                }
                content
            }
            .frame(maxWidth: DesignTokens.Size.wideContentWidth, alignment: .leading)
            .padding(.horizontal, DesignTokens.Spacing.xl)
            .padding(.top, DesignTokens.Spacing.s)
            .padding(.bottom, DesignTokens.Spacing.xxl)
            .frame(maxWidth: .infinity)
        }
        .scrollDismissesKeyboard(.interactively)
        .background { AppBackground() }
        .navigationTitle(title)
        .toolbarVisibility(.hidden, for: .navigationBar)
    }
}

extension ScreenScaffold where Trailing == EmptyView {
    /// A screen with no control beside the title.
    init(_ title: LocalizedStringKey, @ViewBuilder content: () -> Content) {
        self.init(title, trailing: { EmptyView() }, content: content)
    }
}

/// A button holding one SF Symbol, as the "+" beside a screen title.
struct IconButton: View {
    enum Style {
        /// Gradient circle with a glow.
        case accent
        /// Glass circle with an accent symbol.
        case glass
        /// Gradient rounded square, as tall as a text field beside it.
        case accentSquare
    }

    private let systemImage: String
    private let accessibilityLabel: LocalizedStringKey
    private let style: Style
    private let isLoading: Bool
    private let action: () -> Void
    @State private var tapCount = 0
    @Environment(\.isEnabled) private var isEnabled

    /// - Parameters:
    ///   - systemImage: SF Symbol name.
    ///   - accessibilityLabel: What the button does, as "Add ticker".
    ///   - style: Shape and fill.
    ///   - isLoading: Shows a spinner in place of the symbol.
    ///   - action: Runs on tap.
    init(
        systemImage: String,
        accessibilityLabel: LocalizedStringKey,
        style: Style = .accent,
        isLoading: Bool = false,
        action: @escaping () -> Void
    ) {
        self.systemImage = systemImage
        self.accessibilityLabel = accessibilityLabel
        self.style = style
        self.isLoading = isLoading
        self.action = action
    }

    var body: some View {
        Button {
            tapCount += 1
            action()
        } label: {
            surface
                .opacity(isEnabled || isLoading ? 1 : DesignTokens.Motion.disabledOpacity)
        }
        .buttonStyle(.plain)
        .sensoryFeedback(.impact(weight: .light), trigger: tapCount)
        .accessibilityLabel(Text(accessibilityLabel))
        .accessibilityValue(isLoading ? Text("Loading") : Text(verbatim: ""))
    }

    @ViewBuilder
    private var surface: some View {
        switch style {
        case .accent:
            symbol(DesignTokens.Colors.onAccent, side: DesignTokens.Size.minTapTarget)
                .background(DesignTokens.Colors.accentGradient, in: Circle())
                .shadow(DesignTokens.Shadows.glow)
        case .glass:
            symbol(DesignTokens.Colors.accent, side: DesignTokens.Size.minTapTarget)
                .glassSurface(cornerRadius: DesignTokens.Size.minTapTarget / 2)
        case .accentSquare:
            symbol(DesignTokens.Colors.onAccent, side: DesignTokens.Size.fieldHeight)
                .background(DesignTokens.Colors.accentGradient,
                            in: RoundedRectangle(cornerRadius: DesignTokens.Radius.control, style: .continuous))
                .shadow(DesignTokens.Shadows.glow)
        }
    }

    private func symbol(_ color: Color, side: CGFloat) -> some View {
        ZStack {
            if isLoading {
                ProgressView().tint(color)
            } else {
                Image(systemName: systemImage)
                    .font(DesignTokens.Typography.sectionTitle)
                    .foregroundStyle(color)
            }
        }
        .frame(width: side, height: side)
        .contentShape(Rectangle())
    }
}

#if DEBUG
private struct ScreenScaffoldPreview: View {
    var body: some View {
        NavigationStack {
            ScreenScaffold("Watchlist", trailing: {
                IconButton(systemImage: "plus", accessibilityLabel: "Add ticker") {}
            }) {
                HStack {
                    IconButton(systemImage: "plus", accessibilityLabel: "Add", style: .glass) {}
                    IconButton(systemImage: "arrow.right", accessibilityLabel: "Go", style: .accentSquare) {}
                    IconButton(systemImage: "arrow.right", accessibilityLabel: "Go", style: .accentSquare, isLoading: true) {}
                }
                GlassCard("My stocks") {
                    Text("Rows go here").foregroundStyle(DesignTokens.Colors.textSecondary)
                }
            }
        }
    }
}

#Preview("Light") { ScreenScaffoldPreview() }
#Preview("Dark") { ScreenScaffoldPreview().preferredColorScheme(.dark) }
#Preview("Large text") { ScreenScaffoldPreview().dynamicTypeSize(.accessibility3) }
#endif
