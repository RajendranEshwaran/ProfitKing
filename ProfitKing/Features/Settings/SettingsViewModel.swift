import Foundation
import Observation

/// What Settings asks the app to do.
enum SettingsEvent: Equatable {
    case signedOut
}

/// State for the Settings tab.
@Observable
@MainActor
final class SettingsViewModel {
    private(set) var preferences = UserPreferences()
    private(set) var notificationStatus: NotificationAuthorization = .notDetermined
    private(set) var isSigningOut = false
    private(set) var errorMessage: String?
    private(set) var confirmationMessage: String?

    /// Which providers have a key saved.
    private(set) var savedKeys: Set<MarketDataProvider> = []
    /// The provider whose key is being entered, or nil when the key sheet is closed.
    var editingKeyFor: MarketDataProvider?
    /// The key typed into the sheet.
    var keyDraft = ""
    private(set) var isSavingKey = false
    /// Why the last save failed, shown inside the key sheet.
    private(set) var keyErrorMessage: String?

    let accountEmail: String
    let appVersion: String

    private let preferencesStore: any PreferencesStore
    private let activityStore: any ActivityStore
    private let notifications: any NotificationService
    private let authService: any AuthService
    private let marketData: any MarketDataService
    private let keyService: any MarketDataKeyService
    private let onEvent: (SettingsEvent) -> Void

    init(
        preferencesStore: any PreferencesStore,
        activityStore: any ActivityStore,
        notifications: any NotificationService,
        authService: any AuthService,
        marketData: any MarketDataService,
        keyService: any MarketDataKeyService,
        accountEmail: String,
        appVersion: String = SettingsViewModel.bundleVersion,
        onEvent: @escaping (SettingsEvent) -> Void
    ) {
        self.preferencesStore = preferencesStore
        self.activityStore = activityStore
        self.notifications = notifications
        self.authService = authService
        self.marketData = marketData
        self.keyService = keyService
        self.accountEmail = accountEmail
        self.appVersion = appVersion
        self.onEvent = onEvent
    }

    /// "1.0 (1)" from the app bundle.
    nonisolated static var bundleVersion: String {
        let info = Bundle.main.infoDictionary
        let short = info?["CFBundleShortVersionString"] as? String ?? "1.0"
        let build = info?["CFBundleVersion"] as? String ?? "1"
        return "\(short) (\(build))"
    }

    // MARK: Display

    /// "Finnhub · Polygon", or "Sample data" before a Finnhub key is saved.
    var providerName: String { marketData.providerName }

    var isLive: Bool { marketData.isLive }

    var pricesSubtitle: String {
        isLive
            ? String(localized: "Live prices from your own API keys")
            : String(localized: "Add a Finnhub key for live prices")
    }

    func keyStatusText(for provider: MarketDataProvider) -> String {
        savedKeys.contains(provider) ? String(localized: "Saved") : String(localized: "Not set")
    }

    /// What each provider is used for.
    func keyPurpose(for provider: MarketDataProvider) -> String {
        switch provider {
        case .finnhub: String(localized: "Prices, search and live trades")
        case .polygon: String(localized: "Charts")
        }
    }

    var notificationStatusText: String {
        switch notificationStatus {
        case .authorized: String(localized: "On")
        case .denied: String(localized: "Off · turn on in iOS Settings")
        case .notDetermined: String(localized: "Not set")
        }
    }

    var quietHoursText: String {
        guard preferences.quietHoursEnabled else { return String(localized: "Off") }
        return "\(Self.timeText(minutes: preferences.quietStartMinutes)) – \(Self.timeText(minutes: preferences.quietEndMinutes))"
    }

    var retentionText: String {
        String(localized: "\(preferences.historyRetentionDays) days")
    }

    static func timeText(minutes: Int) -> String {
        let components = DateComponents(hour: minutes / 60, minute: minutes % 60)
        let date = Calendar.current.date(from: components) ?? .now
        return date.formatted(date: .omitted, time: .shortened)
    }

    // MARK: Actions

    func load() async {
        preferences = (try? preferencesStore.preferences()) ?? UserPreferences()
        refreshSavedKeys()
        notificationStatus = await notifications.authorizationStatus()
    }

    /// Asks for permission if never asked; otherwise there is nothing the app can change.
    func requestNotifications() async {
        guard notificationStatus == .notDetermined else { return }
        _ = await notifications.requestAuthorization()
        notificationStatus = await notifications.authorizationStatus()
    }

    func setMuteOnWeekends(_ value: Bool) {
        update { $0.muteOnWeekends = value }
    }

    func setQuietHours(enabled: Bool, startMinutes: Int, endMinutes: Int) {
        update {
            $0.quietHoursEnabled = enabled
            $0.quietStartMinutes = startMinutes
            $0.quietEndMinutes = endMinutes
        }
    }

    func setRetention(days: Int) {
        guard UserPreferences.retentionChoices.contains(days) else { return }
        update { $0.historyRetentionDays = days }
    }

    /// Deletes every Activity entry.
    func clearHistory() {
        do {
            try activityStore.deleteEvents(before: .distantFuture)
            confirmationMessage = String(localized: "Alert history cleared.")
        } catch {
            errorMessage = String(localized: "Couldn't clear history. Try again.")
        }
    }

    func signOut() async {
        isSigningOut = true
        await authService.signOut()
        isSigningOut = false
        onEvent(.signedOut)
    }

    // MARK: API keys

    /// Opens the key sheet for `provider` with an empty field. Saved keys are never shown again.
    func editKey(for provider: MarketDataProvider) {
        keyDraft = ""
        keyErrorMessage = nil
        editingKeyFor = provider
    }

    func cancelKeyEdit() {
        editingKeyFor = nil
        keyDraft = ""
        keyErrorMessage = nil
    }

    /// Checks the typed key with the provider and saves it to the Keychain.
    func saveKey() async {
        guard let provider = editingKeyFor, !isSavingKey else { return }
        isSavingKey = true
        keyErrorMessage = nil
        defer { isSavingKey = false }
        do {
            try await keyService.save(keyDraft, for: provider)
            refreshSavedKeys()
            confirmationMessage = String(localized: "\(provider.displayName) key saved.")
            editingKeyFor = nil
            keyDraft = ""
        } catch {
            keyErrorMessage = Self.message(for: error, provider: provider)
        }
    }

    func removeKey(for provider: MarketDataProvider) {
        do {
            try keyService.remove(for: provider)
            refreshSavedKeys()
            confirmationMessage = String(localized: "\(provider.displayName) key removed.")
        } catch {
            errorMessage = String(localized: "Couldn't remove the key. Try again.")
        }
    }

    private func refreshSavedKeys() {
        savedKeys = Set(MarketDataProvider.allCases.filter { keyService.hasKey(for: $0) })
    }

    static func message(for error: MarketDataKeyError, provider: MarketDataProvider) -> String {
        switch error {
        case .empty: String(localized: "Paste your \(provider.displayName) API key.")
        case .rejected(let reason): reason.userMessage
        case .storageFailed: String(localized: "Couldn't save the key on this iPhone. Try again.")
        }
    }

    func dismissMessages() {
        errorMessage = nil
        confirmationMessage = nil
    }

    private func update(_ change: (inout UserPreferences) -> Void) {
        var updated = preferences
        change(&updated)
        do {
            try preferencesStore.savePreferences(updated)
            preferences = updated
        } catch {
            errorMessage = String(localized: "Couldn't save your settings. Try again.")
        }
    }
}
