#if DEBUG
import SwiftUI

/// Wraps a component Preview in padding and the app backdrop, so glass renders as in the app.
struct PreviewSurface<Content: View>: View {
    @ViewBuilder let content: Content

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: DesignTokens.Spacing.l) {
                content
            }
            .padding(DesignTokens.Spacing.xxl)
        }
        .background { AppBackground() }
    }
}
#endif
