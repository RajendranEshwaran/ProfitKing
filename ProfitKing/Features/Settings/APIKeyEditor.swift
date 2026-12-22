import SwiftUI

extension MarketDataProvider: Identifiable {
    nonisolated var id: String { rawValue }
}

/// Sheet to paste a provider's API key. The key is checked with the provider before it's saved.
struct APIKeyEditor: View {
    @Bindable var viewModel: SettingsViewModel
    let provider: MarketDataProvider
    @Environment(\.openURL) private var openURL

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: DesignTokens.Spacing.l) {
                    Text("Paste your \(provider.displayName) API key. It's checked with \(provider.displayName), then kept in this iPhone's Keychain. It's only ever sent to \(provider.displayName).")
                        .font(DesignTokens.Typography.body)
                        .foregroundStyle(DesignTokens.Colors.textSecondary)
                        .fixedSize(horizontal: false, vertical: true)

                    GlassTextField(
                        "API key",
                        text: $viewModel.keyDraft,
                        prompt: "Paste key",
                        kind: .password,
                        contentType: .oneTimeCode
                    )
                    .onSubmit { Task { await viewModel.saveKey() } }

                    if let message = viewModel.keyErrorMessage {
                        Label(message, systemImage: "exclamationmark.triangle.fill")
                            .font(DesignTokens.Typography.caption)
                            .foregroundStyle(DesignTokens.Colors.loss)
                            .fixedSize(horizontal: false, vertical: true)
                            .accessibilityAddTraits(.updatesFrequently)
                    }

                    PrimaryButton("Check and save", isLoading: viewModel.isSavingKey) {
                        Task { await viewModel.saveKey() }
                    }
                    .disabled(viewModel.isSavingKey)

                    if let url = provider.signupURL {
                        Button("Get a free \(provider.displayName) key") { openURL(url) }
                            .buttonStyle(TextLinkButtonStyle())
                            .frame(maxWidth: .infinity)
                    }
                }
                .padding(DesignTokens.Spacing.l)
            }
            .background(AppBackground())
            .navigationTitle("\(provider.displayName) key")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { viewModel.cancelKeyEdit() }
                }
            }
        }
        .tint(DesignTokens.Colors.accent)
        .onChange(of: viewModel.keyErrorMessage) { _, message in
            if let message { AccessibilityNotification.Announcement(message).post() }
        }
    }
}

#if DEBUG
@MainActor
private func previewEditor() -> some View {
    let store = PreviewData.store()
    let viewModel = SettingsViewModel(
        preferencesStore: store, activityStore: store, notifications: PreviewNotificationService(),
        authService: PreviewAuthService(), marketData: SampleMarketDataService(),
        keyService: PreviewMarketDataKeyService(), accountEmail: "you@example.com",
        onEvent: { _ in }
    )
    return APIKeyEditor(viewModel: viewModel, provider: .finnhub)
}

#Preview("Light") { previewEditor() }
#Preview("Dark") { previewEditor().preferredColorScheme(.dark) }
#Preview("Large text") { previewEditor().dynamicTypeSize(.accessibility3) }
#endif
