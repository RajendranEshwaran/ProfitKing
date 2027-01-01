import SwiftUI

/// New alert / Edit alert. Shown as a sheet.
struct AlertEditorView: View {
    @Bindable var viewModel: AlertEditorViewModel
    @State private var isConfirmingDelete = false

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: DesignTokens.Spacing.xl) {
                    stockHeader

                    section("Condition") {
                        SegmentedPicker("Condition", options: AlertEditorViewModel.Kind.allCases, selection: $viewModel.kind) {
                            $0.label
                        }
                        if viewModel.kind == .percent {
                            SegmentedPicker("Direction", options: AlertEditorViewModel.Direction.allCases, selection: $viewModel.direction) {
                                $0.label
                            }
                        }
                    }

                    section(LocalizedStringKey(viewModel.valueLabel)) {
                        ValueStepper(LocalizedStringKey(viewModel.valueLabel), valueText: viewModel.valueText,
                                     onDecrement: viewModel.decrement, onIncrement: viewModel.increment)
                        Text(viewModel.helperText)
                            .font(DesignTokens.Typography.rowDetail)
                            .foregroundStyle(DesignTokens.Colors.textSecondary)
                    }

                    GlassRowGroup("Repeat") {
                        ForEach(AlertRepeat.allCases, id: \.self) { option in
                            SelectableRow(option.optionLabel, isSelected: viewModel.repeatRule == option) {
                                viewModel.repeatRule = option
                            }
                        }
                    }

                    GlassRowGroup {
                        ToggleRow("Only during market hours", subtitle: String(localized: "9:30 AM – 4:00 PM ET, weekdays"),
                                  isOn: $viewModel.marketHoursOnly)
                        ToggleRow("Time-sensitive", subtitle: String(localized: "Breaks through Focus modes"),
                                  isOn: $viewModel.criticalSound)
                        if let day = viewModel.endDayText {
                            ToggleRow("Stop at earnings", subtitle: String(localized: "Turns off at the \(day) report"),
                                      isOn: $viewModel.stopsAtEndDate)
                        }
                    }

                    if let message = viewModel.errorMessage {
                        Text(message)
                            .font(DesignTokens.Typography.rowDetail)
                            .foregroundStyle(DesignTokens.Colors.loss)
                    }

                    if viewModel.isEditing {
                        SecondaryButton("Delete alert", systemImage: "trash") {
                            isConfirmingDelete = true
                        }
                        .tint(DesignTokens.Colors.loss)
                    }
                }
                .frame(maxWidth: DesignTokens.Size.readableContentWidth)
                .padding(DesignTokens.Spacing.xl)
                .frame(maxWidth: .infinity)
            }
            .background { AppBackground() }
            .navigationTitle(viewModel.title)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { viewModel.cancel() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Save") { viewModel.save() }
                        .fontWeight(.semibold)
                        .disabled(!viewModel.canSave)
                }
            }
            .confirmationDialog("Delete this alert?", isPresented: $isConfirmingDelete, titleVisibility: .visible) {
                Button("Delete alert", role: .destructive) { viewModel.delete() }
            }
        }
        .tint(DesignTokens.Colors.accent)
    }

    private var stockHeader: some View {
        HStack(spacing: DesignTokens.Spacing.m) {
            SymbolAvatar(symbol: viewModel.symbol)
            VStack(alignment: .leading, spacing: DesignTokens.Spacing.xxs / 2) {
                Text(viewModel.symbol)
                    .font(DesignTokens.Typography.rowTitle)
                    .foregroundStyle(DesignTokens.Colors.textPrimary)
                Text(viewModel.name)
                    .font(DesignTokens.Typography.rowDetail)
                    .foregroundStyle(DesignTokens.Colors.textSecondary)
            }
        }
        .accessibilityElement(children: .combine)
    }

    private func section<Content: View>(_ title: LocalizedStringKey, @ViewBuilder content: () -> Content) -> some View {
        VStack(alignment: .leading, spacing: DesignTokens.Spacing.s) {
            Text(title)
                .font(DesignTokens.Typography.sectionTitle)
                .foregroundStyle(DesignTokens.Colors.textPrimary)
                .accessibilityAddTraits(.isHeader)
            content()
        }
    }
}

#if DEBUG
@MainActor
private func previewEditor(existing: PriceAlert? = nil) -> AlertEditorView {
    AlertEditorView(viewModel: AlertEditorViewModel(
        symbol: "NVDA", name: "NVIDIA Corp", currentPrice: 142.18, existing: existing,
        alertStore: PreviewData.store(), onFinish: { _ in }
    ))
}

#Preview("Light") { previewEditor() }
#Preview("Dark") { previewEditor(existing: PreviewData.alerts[0]).preferredColorScheme(.dark) }
#Preview("Large text") { previewEditor().dynamicTypeSize(.accessibility3) }
#endif
