import Foundation
import SwiftData

/// Brings data saved by earlier versions to the current rules. Safe to run on every launch:
/// events that already follow the rules are left alone, and nothing is ever deleted.
enum Migration {
    /// Hour used for events that were all-day in 2.0.
    static let allDayHour = 9

    /// Applies the rules to one event; returns true when something changed.
    @discardableResult
    static func upgradeFrom20(_ e: Event, calendar cal: Calendar = DateLogic.calendar) -> Bool {
        var changed = false
        // All-day -> that day at 09:00.
        if e.allDay {
            let day = cal.startOfDay(for: e.start)
            e.start = cal.date(bySettingHour: allDayHour, minute: 0, second: 0, of: day) ?? day
            e.allDay = false
            changed = true
        }
        // Several tags -> keep the first (the tags themselves stay).
        if e.tagIds.count > 1 {
            e.tagIds = [e.tagIds[0]]
            changed = true
        }
        // The end time is not used any more.
        if e.end != e.start {
            e.end = e.start
            changed = true
        }
        // 2.2: only "date and time" or "No date". A date without a time (2.1.2) becomes No date
        // (the old date is not kept). Events without a date never remind.
        if !(e.hasDate && e.hasTime) {
            if e.hasDate || e.hasTime || e.start != Event.noDateStart {
                e.hasDate = false
                e.hasTime = false
                e.start = Event.noDateStart
                e.end = Event.noDateStart
                changed = true
            }
            if e.reminder != .none || e.repeatCount != 1 {
                e.reminder = .none
                e.repeatCount = 1
                changed = true
            }
        }
        if !(1...Reminders.maxRepeat).contains(e.repeatCount) {
            e.repeatCount = min(max(e.repeatCount, 1), Reminders.maxRepeat)
            changed = true
        }
        return changed
    }

    static func run(_ context: ModelContext) {
        let events = (try? context.fetch(FetchDescriptor<Event>())) ?? []
        var any = false
        for e in events where upgradeFrom20(e) { any = true }
        if any { try? context.save() }
        // 2.0 settings that no longer exist.
        UserDefaults.standard.removeObject(forKey: "notificationsEnabled")
        UserDefaults.standard.removeObject(forKey: "defaultReminder")
    }
}
