import SwiftUI

/// The Settings tab.
struct SettingsView: View {
    let viewModel: SettingsViewModel
    @State private var isEditingQuietHours = false
    @State private var isConfirmingClear = false
    @State private var isConfirmingSignOut = false
    @Environment(\.openURL) private var openURL

    var body: some View {
        ScreenScaffold("Settings") {
            GlassRowGroup("Notifications") {
                InfoRow("Allow notifications", value: viewModel.notificationStatusText,
                        valueColor: viewModel.notificationStatus == .authorized ? DesignTokens.Colors.gain : DesignTokens.Colors.textSecondary) {
                    notificationsTapped()
                }
                InfoRow("Quiet hours", value: viewModel.quietHoursText) { isEditingQuietHours = true }
                ToggleRow("Mute on weekends", isOn: Binding(
                    get: { viewModel.preferences.muteOnWeekends },
                    set: { viewModel.setMuteOnWeekends($0) }
                ))
            }

            GlassRowGroup("Market data") {
                InfoRow("Prices", subtitle: viewModel.pricesSubtitle, value: viewModel.providerName)
                ForEach(MarketDataProvider.allCases, id: \.self) { provider in
                    InfoRow(
                        LocalizedStringKey(provider.displayName),
                        subtitle: viewModel.keyPurpose(for: provider),
                        value: viewModel.keyStatusText(for: provider),
                        valueColor: viewModel.savedKeys.contains(provider)
                            ? DesignTokens.Colors.gain : DesignTokens.Colors.textSecondary
                    ) {
                        viewModel.editKey(for: provider)
                    }
                    .accessibilityHint("Enter or replace your API key")
                    .contextMenu {
                        if viewModel.savedKeys.contains(provider) {
                            Button("Remove key", systemImage: "trash", role: .destructive) {
                                viewModel.removeKey(for: provider)
                            }
                        }
                    }
                }
            }

            GlassRowGroup("Storage") {
                Menu {
                    Picker("Keep alert history", selection: Binding(
                        get: { viewModel.preferences.historyRetentionDays },
                        set: { viewModel.setRetention(days: $0) }
                    )) {
                        ForEach(UserPreferences.retentionChoices, id: \.self) { days in
                            Text("\(days) days").tag(days)
                        }
                    }
                } label: {
                    InfoRow("Keep alert history", value: viewModel.retentionText, showsChevron: true)
                }
                .buttonStyle(.plain)
                InfoRow("Clear alert history") { isConfirmingClear = true }
            }

            GlassRowGroup("Account") {
                InfoRow("Signed in as", value: viewModel.accountEmail)
                Button {
                    isConfirmingSignOut = true
                } label: {
                    HStack {
                        Text("Log out")
                            .font(DesignTokens.Typography.rowTitle)
                            .foregroundStyle(DesignTokens.Colors.loss)
                        Spacer()
                        if viewModel.isSigningOut { ProgressView() }
                    }
                    .padding(.horizontal, DesignTokens.Spacing.l)
                    .frame(minHeight: DesignTokens.Size.minTapTarget + DesignTokens.Spacing.s)
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .disabled(viewModel.isSigningOut)
            }

            Text("Version \(viewModel.appVersion) · Prices may be delayed. Not investment advice.")
                .font(DesignTokens.Typography.micro)
                .foregroundStyle(DesignTokens.Colors.textTertiary)
                .multilineTextAlignment(.center)
                .frame(maxWidth: .infinity)
        }
        .task { await viewModel.load() }
        .sheet(isPresented: $isEditingQuietHours) {
            QuietHoursEditor(preferences: viewModel.preferences) { enabled, start, end in
                viewModel.setQuietHours(enabled: enabled, startMinutes: start, endMinutes: end)
            }
            .presentationDetents([.medium, .large])
        }
        .sheet(item: Binding(
            get: { viewModel.editingKeyFor },
            set: { if $0 == nil { viewModel.cancelKeyEdit() } }
        )) { provider in
            APIKeyEditor(viewModel: viewModel, provider: provider)
                .presentationDetents([.medium, .large])
        }
        .confirmationDialog("Delete all alert history?", isPresented: $isConfirmingClear, titleVisibility: .visible) {
            Button("Clear history", role: .destructive) { viewModel.clearHistory() }
        }
        .confirmationDialog("Log out of ProfitKing?", isPresented: $isConfirmingSignOut, titleVisibility: .visible) {
            Button("Log out", role: .destructive) { Task { await viewModel.signOut() } }
        }
        .alert(
            viewModel.errorMessage ?? viewModel.confirmationMessage ?? "",
            isPresented: Binding(
                get: { viewModel.errorMessage != nil || viewModel.confirmationMessage != nil },
                set: { if !$0 { viewModel.dismissMessages() } }
            )
        ) {
            Button("OK", role: .cancel) { viewModel.dismissMessages() }
        }
    }

    private func notificationsTapped() {
        if viewModel.notificationStatus == .notDetermined {
            Task { await viewModel.requestNotifications() }
        } else if let url = URL(string: UIApplication.openNotificationSettingsURLString) {
            openURL(url)
        }
    }
}

/// Sheet to turn quiet hours on or off and pick their start and end.
struct QuietHoursEditor: View {
    @State private var isEnabled: Bool
    @State private var start: Date
    @State private var end: Date
    private let onSave: (Bool, Int, Int) -> Void
    @Environment(\.dismiss) private var dismiss

    init(preferences: UserPreferences, onSave: @escaping (Bool, Int, Int) -> Void) {
        _isEnabled = State(initialValue: preferences.quietHoursEnabled)
        _start = State(initialValue: Self.date(minutes: preferences.quietStartMinutes))
        _end = State(initialValue: Self.date(minutes: preferences.quietEndMinutes))
        self.onSave = onSave
    }

    var body: some View {
        NavigationStack {
            Form {
                Toggle("Quiet hours", isOn: $isEnabled)
                    .tint(DesignTokens.Colors.gain)
                if isEnabled {
                    DatePicker("Start", selection: $start, displayedComponents: .hourAndMinute)
                    DatePicker("End", selection: $end, displayedComponents: .hourAndMinute)
                }
                Section {
                } footer: {
                    Text("Alerts that fire during quiet hours are saved to Activity without a notification.")
                }
            }
            .navigationTitle("Quiet hours")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Save") {
                        onSave(isEnabled, Self.minutes(start), Self.minutes(end))
                        dismiss()
                    }
                    .fontWeight(.semibold)
                }
            }
        }
        .tint(DesignTokens.Colors.accent)
    }

    private static func date(minutes: Int) -> Date {
        Calendar.current.date(from: DateComponents(hour: minutes / 60, minute: minutes % 60)) ?? .now
    }

    private static func minutes(_ date: Date) -> Int {
        let parts = Calendar.current.dateComponents([.hour, .minute], from: date)
        return (parts.hour ?? 0) * 60 + (parts.minute ?? 0)
    }
}

#if DEBUG
@MainActor
private func previewSettings() -> some View {
    let store = PreviewData.store()
    return NavigationStack {
        SettingsView(viewModel: SettingsViewModel(
            preferencesStore: store, activityStore: store, notifications: PreviewNotificationService(),
            authService: PreviewAuthService(), marketData: SampleMarketDataService(),
            keyService: PreviewMarketDataKeyService(), accountEmail: "you@example.com",
            onEvent: { _ in }
        ))
    }
}

#Preview("Light") { previewSettings() }
#Preview("Dark") { previewSettings().preferredColorScheme(.dark) }
#Preview("Large text") { previewSettings().dynamicTypeSize(.accessibility3) }
#endif
