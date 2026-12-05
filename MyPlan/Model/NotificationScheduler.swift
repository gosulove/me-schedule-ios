import Foundation
import SwiftData
import UserNotifications

/// Shows reminders as banners while the app is open.
final class NotificationDelegate: NSObject, UNUserNotificationCenterDelegate {
    static let shared = NotificationDelegate()

    func userNotificationCenter(_ center: UNUserNotificationCenter,
                                willPresent notification: UNNotification) async -> UNNotificationPresentationOptions {
        [.banner, .sound]
    }
}

/// Keeps the pending local notifications in step with the events.
/// `sync` rebuilds the whole set (nearest 64), so edits, deletes, the Notifications switch
/// and opening the app all go through the same path.
enum NotificationScheduler {
    nonisolated(unsafe) private static var running: Task<Void, Never>?

    static func install() {
        UNUserNotificationCenter.current().delegate = NotificationDelegate.shared
    }

    /// Asks for permission the first time it is needed; later calls return at once.
    static func requestAuthorization() async {
        _ = try? await UNUserNotificationCenter.current().requestAuthorization(options: [.alert, .sound])
    }

    /// Rebuild pending notifications. Runs one at a time, in call order.
    static func sync(_ context: ModelContext, requestingPermission: Bool = false) {
        let previous = running
        running = Task { @MainActor in
            await previous?.value
            if requestingPermission { await requestAuthorization() }
            await rebuild(context)
        }
    }

    @MainActor
    private static func rebuild(_ context: ModelContext) async {
        let center = UNUserNotificationCenter.current()
        center.removeAllPendingNotificationRequests()
        guard AppSettings.notificationsEnabled else { return }
        let events = (try? context.fetch(FetchDescriptor<Event>())) ?? []
        let plans = Reminders.plan(events.map(ReminderInput.init), now: Date())
        for plan in plans {
            let content = UNMutableNotificationContent()
            content.title = plan.title
            content.body = plan.body
            content.sound = .default
            let parts = DateLogic.calendar.dateComponents([.year, .month, .day, .hour, .minute, .second], from: plan.fireDate)
            let trigger = UNCalendarNotificationTrigger(dateMatching: parts, repeats: false)
            try? await center.add(UNNotificationRequest(identifier: plan.id, content: content, trigger: trigger))
        }
    }
}
