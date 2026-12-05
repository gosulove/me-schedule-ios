import Foundation

/// Settings stored on this device only.
enum AppSettings {
    static let notificationsKey = "notificationsEnabled"
    static let defaultReminderKey = "defaultReminder"

    static var notificationsEnabled: Bool {
        get { UserDefaults.standard.object(forKey: notificationsKey) as? Bool ?? true }
        set { UserDefaults.standard.set(newValue, forKey: notificationsKey) }
    }

    static var defaultReminder: ReminderOption {
        get { ReminderOption(rawValue: UserDefaults.standard.string(forKey: defaultReminderKey) ?? "") ?? .thirtyMinutes }
        set { UserDefaults.standard.set(newValue.rawValue, forKey: defaultReminderKey) }
    }
}
