import SwiftUI
import UIKit

/// A labelled text field on a glass surface. The password kind adds a Show/Hide button.
struct GlassTextField: View {
    enum Kind {
        case text
        /// Email keyboard, no autocapitalization or autocorrection.
        case email
        /// Secure entry with a Show/Hide toggle.
        case password
    }

    private let label: LocalizedStringKey
    private let prompt: LocalizedStringResource
    @Binding private var text: String
    private let kind: Kind
    private let contentType: UITextContentType?
    private let showsLabel: Bool
    @State private var isRevealed = false

    /// - Parameters:
    ///   - label: Visible label above the field; also its VoiceOver label.
    ///   - text: The edited text.
    ///   - prompt: Placeholder shown while the field is empty. Shown as plain text, so an email address stays grey instead of becoming a link.
    ///   - kind: Controls keyboard, autocorrection and secure entry.
    ///   - contentType: AutoFill hint. Defaults to one that fits `kind`.
    ///   - showsLabel: Pass false when a heading already names the field. VoiceOver still reads the label.
    init(
        _ label: LocalizedStringKey,
        text: Binding<String>,
        prompt: LocalizedStringResource,
        kind: Kind = .text,
        contentType: UITextContentType? = nil,
        showsLabel: Bool = true
    ) {
        self.showsLabel = showsLabel
        self.label = label
        self._text = text
        self.prompt = prompt
        self.kind = kind
        self.contentType = contentType ?? Self.defaultContentType(for: kind)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: DesignTokens.Spacing.xs) {
            if showsLabel {
                Text(label)
                    .font(DesignTokens.Typography.fieldLabel)
                    .foregroundStyle(DesignTokens.Colors.textSecondary)
                    .accessibilityHidden(true)
            }

            HStack(spacing: 0) {
                field
                    .font(DesignTokens.Typography.fieldInput)
                    .foregroundStyle(DesignTokens.Colors.textPrimary)
                    .textContentType(contentType)
                    .frame(maxWidth: .infinity, minHeight: DesignTokens.Size.fieldHeight)
                if kind == .password {
                    revealButton
                }
            }
            .padding(.leading, DesignTokens.Size.fieldInset)
            .padding(.trailing, kind == .password ? DesignTokens.Spacing.xxs : DesignTokens.Size.fieldInset)
            .glassSurface(cornerRadius: DesignTokens.Radius.control, showsShadow: false)
        }
    }

    @ViewBuilder
    private var field: some View {
        let promptText = Text(String(localized: prompt)).foregroundStyle(DesignTokens.Colors.textTertiary)
        switch kind {
        case .text:
            TextField(text: $text, prompt: promptText) { Text(label) }
        case .email:
            TextField(text: $text, prompt: promptText) { Text(label) }
                .keyboardType(.emailAddress)
                .textInputAutocapitalization(.never)
                .autocorrectionDisabled()
        case .password:
            Group {
                if isRevealed {
                    TextField(text: $text, prompt: promptText) { Text(label) }
                } else {
                    SecureField(text: $text, prompt: promptText) { Text(label) }
                }
            }
            .textInputAutocapitalization(.never)
            .autocorrectionDisabled()
        }
    }

    private var revealButton: some View {
        Button(isRevealed ? "Hide" : "Show") {
            isRevealed.toggle()
        }
        .buttonStyle(TextLinkButtonStyle(emphasis: true))
        .padding(.horizontal, DesignTokens.Spacing.sm)
        .accessibilityLabel(isRevealed ? Text("Hide password") : Text("Show password"))
    }

    private static func defaultContentType(for kind: Kind) -> UITextContentType? {
        switch kind {
        case .text: nil
        case .email: .emailAddress
        case .password: .password
        }
    }
}

private struct GlassTextFieldPreview: View {
    @State private var email = ""
    @State private var password = "hunter22"

    var body: some View {
        VStack(spacing: DesignTokens.Spacing.ml) {
            GlassTextField("Email", text: $email, prompt: "you@example.com", kind: .email)
            GlassTextField("Password", text: $password, prompt: "Your password", kind: .password)
        }
        .padding(DesignTokens.Spacing.xxl)
        .frame(maxHeight: .infinity)
        .background { AppBackground() }
    }
}

#Preview("Light") { GlassTextFieldPreview() }
#Preview("Dark") { GlassTextFieldPreview().preferredColorScheme(.dark) }
#Preview("Large text") { GlassTextFieldPreview().dynamicTypeSize(.accessibility3) }
