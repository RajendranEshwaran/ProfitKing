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

/// A round glass button holding one SF Symbol, as the "+" beside a screen title.
struct IconButton: View {
    private let systemImage: String
    private let accessibilityLabel: LocalizedStringKey
    private let action: () -> Void
    @State private var tapCount = 0

    /// - Parameters:
    ///   - systemImage: SF Symbol name.
    ///   - accessibilityLabel: What the button does, as "Add ticker".
    ///   - action: Runs on tap.
    init(systemImage: String, accessibilityLabel: LocalizedStringKey, action: @escaping () -> Void) {
        self.systemImage = systemImage
        self.accessibilityLabel = accessibilityLabel
        self.action = action
    }

    var body: some View {
        Button {
            tapCount += 1
            action()
        } label: {
            Image(systemName: systemImage)
                .font(DesignTokens.Typography.sectionTitle)
                .foregroundStyle(DesignTokens.Colors.onAccent)
                .frame(width: DesignTokens.Size.minTapTarget, height: DesignTokens.Size.minTapTarget)
                .background(DesignTokens.Colors.accentGradient, in: Circle())
                .shadow(DesignTokens.Shadows.glow)
        }
        .buttonStyle(.plain)
        .sensoryFeedback(.impact(weight: .light), trigger: tapCount)
        .accessibilityLabel(Text(accessibilityLabel))
    }
}

#if DEBUG
private struct ScreenScaffoldPreview: View {
    var body: some View {
        NavigationStack {
            ScreenScaffold("Watchlist", trailing: {
                IconButton(systemImage: "plus", accessibilityLabel: "Add ticker") {}
            }) {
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
