#if DEBUG
/// A `NotificationService` for SwiftUI Previews that reports a fixed status and delivers nothing.
struct PreviewNotificationService: NotificationService {
    var status: NotificationAuthorization = .authorized

    func authorizationStatus() async -> NotificationAuthorization { status }
    func requestAuthorization() async -> Bool { status == .authorized }
    func deliver(_ notification: AlertNotification) async {}
}
#endif
