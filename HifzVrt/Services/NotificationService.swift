import Foundation
import UserNotifications

/// Local notifications: morning plan, late surahs, evening reminder.
final class NotificationService: NSObject, UNUserNotificationCenterDelegate {
    static let shared = NotificationService()

    struct Item {
        let id: String
        let date: Date
        let title: String
        let body: String
    }

    private var center: UNUserNotificationCenter { UNUserNotificationCenter.current() }

    func requestAuthorization() async -> Bool {
        (try? await center.requestAuthorization(options: [.alert, .sound, .badge])) ?? false
    }

    func authorizationStatus() async -> UNAuthorizationStatus {
        await center.notificationSettings().authorizationStatus
    }

    /// Replaces every pending reminder with `items`.
    func replace(_ items: [Item]) {
        center.removeAllPendingNotificationRequests()
        items.forEach(add)
    }

    func add(_ item: Item) {
        let content = UNMutableNotificationContent()
        content.title = item.title
        content.body = item.body
        content.sound = .default
        let trigger = UNTimeIntervalNotificationTrigger(timeInterval: max(1, item.date.timeIntervalSinceNow), repeats: false)
        center.add(UNNotificationRequest(identifier: item.id, content: content, trigger: trigger), withCompletionHandler: nil)
    }

    /// Sends a preview a couple of seconds from now (also shown while the app is open).
    func sendPreview(title: String, body: String) {
        Task {
            _ = await requestAuthorization()
            add(Item(id: "hifz-preview-\(UUID().uuidString)", date: Date().addingTimeInterval(2), title: title, body: body))
        }
    }

    // Show banners even when the app is in the foreground.
    func userNotificationCenter(_ center: UNUserNotificationCenter,
                                willPresent notification: UNNotification,
                                withCompletionHandler completionHandler: @escaping (UNNotificationPresentationOptions) -> Void) {
        completionHandler([.banner, .list, .sound])
    }
}
