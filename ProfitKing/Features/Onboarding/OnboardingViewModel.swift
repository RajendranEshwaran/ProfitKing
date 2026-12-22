import Foundation
import Observation

/// State for Onboarding: ask for notification permission, then finish.
@Observable
@MainActor
final class OnboardingViewModel {
    private(set) var isRequesting = false

    private let notifications: any NotificationService
    private let preferencesStore: any PreferencesStore
    private let onFinish: () -> Void

    init(notifications: any NotificationService, preferencesStore: any PreferencesStore, onFinish: @escaping () -> Void) {
        self.notifications = notifications
        self.preferencesStore = preferencesStore
        self.onFinish = onFinish
    }

    /// Shows the system permission prompt, then finishes whatever the answer.
    func turnOnNotifications() async {
        guard !isRequesting else { return }
        isRequesting = true
        _ = await notifications.requestAuthorization()
        isRequesting = false
        finish()
    }

    /// Finishes without asking. Settings can ask later.
    func notNow() {
        finish()
    }

    private func finish() {
        if var preferences = try? preferencesStore.preferences() {
            preferences.hasCompletedOnboarding = true
            try? preferencesStore.savePreferences(preferences)
        }
        onFinish()
    }
}
