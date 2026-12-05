import Foundation
import SwiftData
import UserNotifications

/// Shows reminders as banners while the app is open, and sends a tapped notification to Home.
final class NotificationDelegate: NSObject, UNUserNotificationCenterDelegate {
    static let shared = NotificationDelegate()

    /// Set by RootView. A tap that arrives before it is set (cold start) is kept and delivered then.
    @MainActor var onOpen: (() -> Void)? {
        didSet { if pendingOpen, let onOpen { pendingOpen = false; onOpen() } }
    }
    @MainActor private var pendingOpen = false

    func userNotificationCenter(_ center: UNUserNotificationCenter,
                                didReceive response: UNNotificationResponse) async {
        await MainActor.run {
            if let onOpen { onOpen() } else { pendingOpen = true }
        }
    }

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
