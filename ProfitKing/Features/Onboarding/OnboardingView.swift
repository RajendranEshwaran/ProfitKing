import SwiftUI

/// Onboarding: what alerts do, and a request to turn on notifications.
struct OnboardingView: View {
    let viewModel: OnboardingViewModel

    var body: some View {
        GeometryReader { proxy in
            ScrollView {
                VStack(alignment: .leading, spacing: 0) {
                    IconBadge(systemImage: "bell.badge")
                        .scaleEffect(1.4, anchor: .topLeading)
                        .padding(.bottom, DesignTokens.Spacing.l)
                    Text("Never miss a move")
                        .font(DesignTokens.Typography.screenTitle)
                        .foregroundStyle(DesignTokens.Colors.textPrimary)
                        .accessibilityAddTraits(.isHeader)
                        .padding(.top, DesignTokens.Spacing.xxl)
                    Text("Turn on notifications and we'll tell you the moment a stock hits your price.")
                        .font(DesignTokens.Typography.body)
                        .foregroundStyle(DesignTokens.Colors.textSecondary)
                        .padding(.top, DesignTokens.Spacing.s)

                    GlassCard {
                        FeatureRow(systemImage: "bolt", title: "Real-time prices",
                                   detail: "Prices update live while the app is open.")
                        FeatureRow(systemImage: "bell", title: "Smart alerts",
                                   detail: "Above, below, or a percent move. Once, daily, or every time.")
                        FeatureRow(systemImage: "moon", title: "Quiet hours",
                                   detail: "Silence alerts overnight and on weekends.")
                    }
                    .padding(.top, DesignTokens.Spacing.xxxl)

                    Spacer(minLength: DesignTokens.Spacing.xxl)

                    VStack(spacing: DesignTokens.Spacing.sm) {
                        PrimaryButton("Turn on notifications", isLoading: viewModel.isRequesting) {
                            Task { await viewModel.turnOnNotifications() }
                        }
                        Button("Not now") { viewModel.notNow() }
                            .buttonStyle(TextLinkButtonStyle())
                            .disabled(viewModel.isRequesting)
                    }
                }
                .frame(maxWidth: DesignTokens.Size.readableContentWidth)
                .padding(.horizontal, DesignTokens.Spacing.xxl)
                .padding(.top, DesignTokens.Spacing.screenTop)
                .padding(.bottom, DesignTokens.Spacing.xxl)
                .frame(maxWidth: .infinity, minHeight: proxy.size.height)
            }
            .scrollBounceBehavior(.basedOnSize)
        }
        .background { AppBackground() }
    }
}

#if DEBUG
@MainActor
private func previewOnboarding() -> OnboardingView {
    OnboardingView(viewModel: OnboardingViewModel(
        notifications: PreviewNotificationService(), preferencesStore: PreviewData.store(onboarded: false), onFinish: {}
    ))
}

#Preview("Light") { previewOnboarding() }
#Preview("Dark") { previewOnboarding().preferredColorScheme(.dark) }
#Preview("Large text") { previewOnboarding().dynamicTypeSize(.accessibility3) }
#endif
