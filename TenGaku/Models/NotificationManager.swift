import UserNotifications

/// Handles requesting permission and sending a local (iOS banner) notification.
final class NotificationManager: NSObject, UNUserNotificationCenterDelegate {
    static let shared = NotificationManager()

    private override init() {
        super.init()
        UNUserNotificationCenter.current().delegate = self
    }

    /// Call at launch so the delegate is in place before any notification arrives.
    func configure() {}

    func sendTestNotification() {
        let content = UNMutableNotificationContent()
        content.title = "TenGaku"
        content.body = "Notification is working correctly"
        content.sound = .default

        let trigger = UNTimeIntervalNotificationTrigger(timeInterval: 1, repeats: false)
        let request = UNNotificationRequest(
            identifier: UUID().uuidString,
            content: content,
            trigger: trigger
        )

        Task {
            guard await requestPermission() else { return }
            try? await UNUserNotificationCenter.current().add(request)
        }
    }

    /// Schedules a repeating daily reminder at the given time.
    func scheduleDailyReminder(hour: Int, minute: Int) {
        let content = UNMutableNotificationContent()
        content.title = "TenGaku"
        content.body = "Keep your streak — study today!"
        content.sound = .default

        var components = DateComponents()
        components.hour = hour
        components.minute = minute

        let trigger = UNCalendarNotificationTrigger(dateMatching: components, repeats: true)
        let request = UNNotificationRequest(
            identifier: "dailyReminder",
            content: content,
            trigger: trigger
        )

        Task {
            guard await requestPermission() else { return }
            let center = UNUserNotificationCenter.current()
            center.removePendingNotificationRequests(withIdentifiers: ["dailyReminder"])
            try? await center.add(request)
        }
    }

    func cancelDailyReminder() {
        UNUserNotificationCenter.current()
            .removePendingNotificationRequests(withIdentifiers: ["dailyReminder"])
    }

    private func requestPermission() async -> Bool {
        (try? await UNUserNotificationCenter.current()
            .requestAuthorization(options: [.alert, .sound, .badge])) ?? false
    }

    /// Shows the banner even while the app is open. iOS calls this off the main
    /// thread, so it's nonisolated; without that, the app's main-thread default
    /// can stop iOS from finding it and foreground notifications are hidden.
    nonisolated func userNotificationCenter(
        _ center: UNUserNotificationCenter,
        willPresent notification: UNNotification,
        withCompletionHandler completionHandler: @escaping (UNNotificationPresentationOptions) -> Void
    ) {
        completionHandler([.banner, .list, .sound])
    }
}
