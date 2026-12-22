import SwiftUI

/// A glass search field with a magnifier and a clear button.
struct GlassSearchField: View {
    private let prompt: LocalizedStringResource
    @Binding private var text: String

    /// - Parameters:
    ///   - prompt: Placeholder, also the VoiceOver label.
    ///   - text: The query.
    init(_ prompt: LocalizedStringResource, text: Binding<String>) {
        self.prompt = prompt
        self._text = text
    }

    var body: some View {
        HStack(spacing: DesignTokens.Spacing.s) {
            Image(systemName: "magnifyingglass")
                .foregroundStyle(DesignTokens.Colors.textTertiary)
                .accessibilityHidden(true)
            TextField(text: $text, prompt: Text(String(localized: prompt)).foregroundStyle(DesignTokens.Colors.textTertiary)) {
                Text(String(localized: prompt))
            }
            .font(DesignTokens.Typography.fieldInput)
            .foregroundStyle(DesignTokens.Colors.textPrimary)
            .textInputAutocapitalization(.characters)
            .autocorrectionDisabled()
            .submitLabel(.search)
            if !text.isEmpty {
                Button {
                    text = ""
                } label: {
                    Image(systemName: "xmark.circle.fill")
                        .foregroundStyle(DesignTokens.Colors.textTertiary)
                        .frame(width: DesignTokens.Size.minTapTarget, height: DesignTokens.Size.minTapTarget)
                }
                .buttonStyle(.plain)
                .accessibilityLabel(Text("Clear search"))
            }
        }
        .padding(.leading, DesignTokens.Size.fieldInset)
        .frame(minHeight: DesignTokens.Size.fieldHeight)
        .glassSurface(cornerRadius: DesignTokens.Radius.control, showsShadow: false)
    }
}

#if DEBUG
private struct GlassSearchFieldPreview: View {
    @State private var query = "nv"

    var body: some View {
        PreviewSurface {
            GlassSearchField("Symbol or company", text: $query)
        }
    }
}

#Preview("Light") { GlassSearchFieldPreview() }
#Preview("Dark") { GlassSearchFieldPreview().preferredColorScheme(.dark) }
#Preview("Large text") { GlassSearchFieldPreview().dynamicTypeSize(.accessibility3) }
#endif
