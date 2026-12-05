import Foundation

struct ReminderInput {
    let id: UUID
    let title: String
    let start: Date
    let end: Date
    let allDay: Bool
    let reminder: ReminderOption
    let location: String
}

extension ReminderInput: Schedulable {}

extension ReminderInput {
    init(_ e: Event) {
        self.init(id: e.uid, title: e.title, start: e.start, end: e.end, allDay: e.allDay,
                  reminder: e.reminder, location: e.location)
    }
}

struct ReminderPlan: Equatable {
    let id: String
    let fireDate: Date
    let title: String
    let body: String
}

/// Reminder times and the set of notifications to schedule. Pure logic, no system calls.
enum Reminders {
    /// iOS keeps at most 64 pending local notifications.
    static let pendingLimit = 64
    /// All-day events count their reminder from 09:00 on the day.
    static let allDayBaseHour = 9

    static func fireDate(start: Date, allDay: Bool, reminder: ReminderOption,
                         calendar cal: Calendar = DateLogic.calendar) -> Date? {
        guard let lead = reminder.leadTime else { return nil }
        let base: Date
        if allDay {
            base = cal.date(bySettingHour: allDayBaseHour, minute: 0, second: 0, of: cal.startOfDay(for: start))
                ?? cal.startOfDay(for: start)
        } else {
            base = start
        }
        return base.addingTimeInterval(-lead)
    }

    /// "12:00 - 13:30 · Din Tai Fung" (time, then location when there is one).
    static func body<E: Schedulable>(_ e: E, location: String) -> String {
        let range = Fmt.timeRange(e)
        return location.isEmpty ? range : "\(range) · \(location)"
    }

    /// The reminders to keep pending: future fire times only, soonest first, at most `limit`.
    static func plan(_ inputs: [ReminderInput], now: Date, limit: Int = pendingLimit,
                     calendar cal: Calendar = DateLogic.calendar) -> [ReminderPlan] {
        let all: [ReminderPlan] = inputs.compactMap { e in
            guard let fire = fireDate(start: e.start, allDay: e.allDay, reminder: e.reminder, calendar: cal),
                  fire > now else { return nil }
            return ReminderPlan(id: e.id.uuidString, fireDate: fire, title: e.title, body: body(e, location: e.location))
        }
        return Array(all.sorted { $0.fireDate < $1.fireDate }.prefix(limit))
    }
}
