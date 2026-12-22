import SwiftUI

/// The Sign up screen. Renders `SignupViewModel` state and forwards every action to it.
struct SignupView: View {
    @State private var viewModel: SignupViewModel
    @FocusState private var focusedField: Field?

    private enum Field: Hashable {
        case name
        case email
        case password
    }

    /// - Parameter viewModel: The screen's state and actions.
    init(viewModel: SignupViewModel) {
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
            fields
                .padding(.top, DesignTokens.Spacing.xxxl)
            CheckboxRow("I agree to the Terms of Service and Privacy Policy.", isOn: $viewModel.agreedToTerms)
                .padding(.top, DesignTokens.Spacing.l)
            if let errorMessage = viewModel.errorMessage {
                Text(errorMessage)
                    .font(DesignTokens.Typography.caption)
                    .foregroundStyle(DesignTokens.Colors.loss)
                    .padding(.top, DesignTokens.Spacing.s)
            }
            VStack(spacing: DesignTokens.Spacing.sm) {
                PrimaryButton("Create account", isLoading: viewModel.pending == .email) {
                    focusedField = nil
                    Task { await viewModel.createAccount() }
                }
                .disabled(!viewModel.canSubmit && viewModel.pending != .email)
                .accessibilityHint(viewModel.submitHint.map { Text($0) } ?? Text(verbatim: ""))

                LabeledDivider("or")
                    .padding(.vertical, DesignTokens.Spacing.s)

                SecondaryButton("Sign up with Apple", systemImage: "apple.logo", variant: .inverse,
                                isLoading: viewModel.pending == .apple) {
                    focusedField = nil
                    Task { await viewModel.signUpWithApple() }
                }
                .disabled(viewModel.isBusy && viewModel.pending != .apple)
            }
            .padding(.top, DesignTokens.Spacing.xl)
            Spacer(minLength: DesignTokens.Spacing.xxl)
            footer
        }
    }

    private var header: some View {
        VStack(alignment: .leading, spacing: 0) {
            AppLogoBadge()
            Text("Create your account")
                .font(DesignTokens.Typography.screenTitle)
                .foregroundStyle(DesignTokens.Colors.textPrimary)
                .accessibilityAddTraits(.isHeader)
                .padding(.top, DesignTokens.Spacing.xxl)
            Text("Track prices and get alerts the moment they move.")
                .font(DesignTokens.Typography.body)
                .foregroundStyle(DesignTokens.Colors.textSecondary)
                .padding(.top, DesignTokens.Spacing.s)
        }
    }

    private var fields: some View {
        VStack(alignment: .leading, spacing: DesignTokens.Spacing.ml) {
            GlassTextField("Name", text: $viewModel.name, prompt: "Your name", contentType: .name)
                .focused($focusedField, equals: .name)
                .submitLabel(.next)
                .onSubmit { focusedField = .email }

            GlassTextField("Email", text: $viewModel.email, prompt: "you@example.com", kind: .email)
                .focused($focusedField, equals: .email)
                .submitLabel(.next)
                .onSubmit { focusedField = .password }

            VStack(alignment: .leading, spacing: DesignTokens.Spacing.s) {
                GlassTextField("Password", text: $viewModel.password, prompt: "At least 8 characters",
                               kind: .password, contentType: .newPassword)
                    .focused($focusedField, equals: .password)
                    .submitLabel(.done)
                    .onSubmit { focusedField = nil }
                StrengthMeter(
                    filledSegments: viewModel.strength.filledSegments,
                    message: viewModel.strength.message,
                    tint: viewModel.strength.isAcceptable ? DesignTokens.Colors.gain : DesignTokens.Colors.loss
                )
            }
        }
    }

    private var footer: some View {
        ViewThatFits(in: .horizontal) {
            HStack(spacing: DesignTokens.Spacing.xxs) { footerPrompt; loginButton }
            VStack(spacing: 0) { footerPrompt; loginButton }
        }
        .frame(maxWidth: .infinity)
    }

    private var footerPrompt: some View {
        Text("Already have an account?")
            .font(DesignTokens.Typography.footer)
            .foregroundStyle(DesignTokens.Colors.textSecondary)
    }

    private var loginButton: some View {
        Button("Log in") { viewModel.showLogin() }
            .buttonStyle(TextLinkButtonStyle(emphasis: true))
    }
}

#if DEBUG
private func previewSignup() -> SignupView {
    SignupView(viewModel: SignupViewModel(authService: PreviewAuthService(), onEvent: { _ in }))
}

#Preview("Light") { previewSignup() }
#Preview("Dark") { previewSignup().preferredColorScheme(.dark) }
#Preview("Large text") { previewSignup().dynamicTypeSize(.accessibility3) }
#endif
