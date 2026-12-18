import SwiftUI

/// The Log in screen. Renders `LoginViewModel` state and forwards every action to it.
struct LoginView: View {
    @State private var viewModel: LoginViewModel
    @FocusState private var focusedField: Field?

    private enum Field: Hashable {
        case email
        case password
    }

    /// - Parameter viewModel: The screen's state and actions.
    init(viewModel: LoginViewModel) {
        _viewModel = State(initialValue: viewModel)
    }

    var body: some View {
        GeometryReader { proxy in
            ScrollView {
                content
                    .frame(maxWidth: DesignTokens.Size.readableContentWidth)
                    .padding(.horizontal, DesignTokens.Spacing.xxl)
                    .padding(.top, DesignTokens.Spacing.screenTop)
                    .padding(.bottom, DesignTokens.Spacing.xxl)
                    .frame(maxWidth: .infinity, minHeight: proxy.size.height)
            }
            .scrollBounceBehavior(.basedOnSize)
            .scrollDismissesKeyboard(.interactively)
        }
        .background { AppBackground() }
        .onChange(of: viewModel.errorMessage) { _, message in
            if let message {
                AccessibilityNotification.Announcement(message).post()
            }
        }
    }

    private var content: some View {
        VStack(alignment: .leading, spacing: 0) {
            header
            credentialFields
                .padding(.top, DesignTokens.Spacing.xxxl)
            if let errorMessage = viewModel.errorMessage {
                Text(errorMessage)
                    .font(DesignTokens.Typography.caption)
                    .foregroundStyle(DesignTokens.Colors.loss)
                    .padding(.top, DesignTokens.Spacing.s)
            }
            primaryActions
                .padding(.top, DesignTokens.Spacing.xl)
            LabeledDivider("or")
                .padding(.vertical, DesignTokens.Spacing.xl)
            providerButtons
            Spacer(minLength: DesignTokens.Spacing.xxl)
            footer
        }
    }

    private var header: some View {
        VStack(alignment: .leading, spacing: 0) {
            AppLogoBadge()
            Text("Welcome back")
                .font(DesignTokens.Typography.screenTitle)
                .foregroundStyle(DesignTokens.Colors.textPrimary)
                .accessibilityAddTraits(.isHeader)
                .padding(.top, DesignTokens.Spacing.xxl)
            Text("Log in to sync your watchlist and alerts.")
                .font(DesignTokens.Typography.body)
                .foregroundStyle(DesignTokens.Colors.textSecondary)
                .padding(.top, DesignTokens.Spacing.s)
        }
    }

    private var credentialFields: some View {
        VStack(alignment: .leading, spacing: DesignTokens.Spacing.ml) {
            GlassTextField(
                "Email",
                text: $viewModel.email,
                prompt: "you@example.com",
                kind: .email,
                contentType: .username
            )
            .focused($focusedField, equals: .email)
            .submitLabel(.next)
            .onSubmit { focusedField = .password }

            GlassTextField(
                "Password",
                text: $viewModel.password,
                prompt: "Your password",
                kind: .password
            )
            .focused($focusedField, equals: .password)
            .submitLabel(.go)
            .onSubmit { Task { await viewModel.signIn() } }

            Button("Forgot password?") { viewModel.forgotPasswordTapped() }
                .buttonStyle(TextLinkButtonStyle())
                .frame(maxWidth: .infinity, alignment: .trailing)
        }
    }

    private var primaryActions: some View {
        VStack(spacing: DesignTokens.Spacing.sm) {
            PrimaryButton("Log in", isLoading: viewModel.pendingAction == .password) {
                focusedField = nil
                Task { await viewModel.signIn() }
            }
            .disabled(!viewModel.canSubmit && viewModel.pendingAction != .password)

            providerButton("Log in with Face ID", systemImage: "faceid", provider: .faceID)
        }
    }

    private var providerButtons: some View {
        VStack(spacing: DesignTokens.Spacing.sm) {
            providerButton("Continue with Apple", systemImage: "apple.logo", provider: .apple, variant: .inverse)
            providerButton("Continue with Google", provider: .google)
        }
    }

    private func providerButton(
        _ title: LocalizedStringKey,
        systemImage: String? = nil,
        provider: AuthProvider,
        variant: SecondaryButtonStyle.Variant = .glass
    ) -> some View {
        let isRunning = viewModel.pendingAction == .provider(provider)
        return SecondaryButton(title, systemImage: systemImage, variant: variant, isLoading: isRunning) {
            focusedField = nil
            Task { await viewModel.signIn(with: provider) }
        }
        .disabled(viewModel.isBusy && !isRunning)
    }

    private var footer: some View {
        ViewThatFits(in: .horizontal) {
            HStack(spacing: DesignTokens.Spacing.xxs) { footerPrompt; createAccountButton }
            VStack(spacing: 0) { footerPrompt; createAccountButton }
        }
        .frame(maxWidth: .infinity)
    }

    private var footerPrompt: some View {
        Text("New here?")
            .font(DesignTokens.Typography.footer)
            .foregroundStyle(DesignTokens.Colors.textSecondary)
    }

    private var createAccountButton: some View {
        Button("Create an account") { viewModel.createAccountTapped() }
            .buttonStyle(TextLinkButtonStyle(emphasis: true))
    }
}

#if DEBUG
private func previewLogin(result: Result<UserSession, AuthError> = .success(.preview)) -> LoginView {
    LoginView(viewModel: LoginViewModel(authService: PreviewAuthService(result: result), onEvent: { _ in }))
}

#Preview("Light") { previewLogin() }
#Preview("Dark") { previewLogin().preferredColorScheme(.dark) }
#Preview("Large text") { previewLogin().dynamicTypeSize(.accessibility3) }
#Preview("Landscape", traits: .landscapeLeft) { previewLogin() }
#endif
