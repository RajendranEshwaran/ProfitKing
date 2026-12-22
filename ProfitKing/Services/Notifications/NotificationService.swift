import Foundation
import UserNotifications

/// Whether the app may show notifications.
nonisolated enum NotificationAuthorization: Equatable, Sendable {
    case notDetermined
    case denied
    case authorized
}

/// A local notification for an alert that fired.
nonisolated struct AlertNotification: Equatable, Sendable {
    let id: String
    let title: String
    let body: String
    /// Breaks through Focus where the system allows it (needs the Time Sensitive capability).
    let isTimeSensitive: Bool
}

/// Asks for permission and delivers alert notifications.
protocol NotificationService: Sendable {
    func authorizationStatus() async -> NotificationAuthorization
    /// Shows the system prompt if the user hasn't decided yet. Returns true if allowed.
    func requestAuthorization() async -> Bool
    func deliver(_ notification: AlertNotification) async
}

/// Delivers notifications through `UNUserNotificationCenter`.
nonisolated struct UserNotificationService: NotificationService {
    private var center: UNUserNotificationCenter { .current() }

    func authorizationStatus() async -> NotificationAuthorization {
        switch await center.notificationSettings().authorizationStatus {
        case .notDetermined: .notDetermined
        case .denied: .denied
        default: .authorized
        }
    }

    func requestAuthorization() async -> Bool {
        (try? await center.requestAuthorization(options: [.alert, .sound, .badge])) ?? false
    }

    func deliver(_ notification: AlertNotification) async {
        let content = UNMutableNotificationContent()
        content.title = notification.title
        content.body = notification.body
        content.sound = .default
        content.interruptionLevel = notification.isTimeSensitive ? .timeSensitive : .active
        let request = UNNotificationRequest(identifier: notification.id, content: content, trigger: nil)
        try? await center.add(request)
    }
}

/// Shows alert notifications as banners while the app is open.
/// Alerts are only checked while the app runs, so without this they would never appear.
final class ForegroundNotificationPresenter: NSObject, UNUserNotificationCenterDelegate {
    nonisolated func userNotificationCenter(
        _ center: UNUserNotificationCenter,
        willPresent notification: UNNotification
    ) async -> UNNotificationPresentationOptions {
        [.banner, .list, .sound]
    }
}
