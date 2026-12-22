import SwiftUI

/// A tab's navigation container: `NavigationSplitView` on iPad (regular width),
/// `NavigationStack` on iPhone (compact width).
struct AdaptiveNavigation<Root: View, Destination: View>: View {
    @Bindable private var router: NavigationRouter
    private let root: Root
    private let destination: (AppRoute) -> Destination
    private let placeholder: LocalizedStringKey
    @Environment(\.horizontalSizeClass) private var horizontalSizeClass

    /// - Parameters:
    ///   - router: The tab's navigation state.
    ///   - placeholder: Shown in the iPad detail column before anything is chosen.
    ///   - root: The tab's first screen.
    ///   - destination: Builds the screen for a route.
    init(
        router: NavigationRouter,
        placeholder: LocalizedStringKey,
        @ViewBuilder root: () -> Root,
        @ViewBuilder destination: @escaping (AppRoute) -> Destination
    ) {
        self.router = router
        self.placeholder = placeholder
        self.root = root()
        self.destination = destination
    }

    private var isSplit: Bool { horizontalSizeClass == .regular }

    var body: some View {
        Group {
            if isSplit {
                NavigationSplitView {
                    root
                        .navigationSplitViewColumnWidth(
                            min: DesignTokens.Size.dashboardColumnMin,
                            ideal: DesignTokens.Size.readableContentWidth
                        )
                } detail: {
                    NavigationStack {
                        if let route = router.detail {
                            destination(route)
                                .id(route)
                        } else {
                            EmptyStateView(systemImage: "chart.line.uptrend.xyaxis", title: placeholder,
                                           message: "Choose one from the list.")
                                .frame(maxWidth: .infinity, maxHeight: .infinity)
                                .background { AppBackground() }
                        }
                    }
                }
            } else {
                NavigationStack(path: $router.path) {
                    root.navigationDestination(for: AppRoute.self, destination: destination)
                }
            }
        }
        .onChange(of: isSplit, initial: true) { _, split in
            router.setUsesSplitView(split)
        }
    }
}
