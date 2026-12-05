import Foundation

protocol Schedulable {
    var start: Date { get }
    var end: Date { get }
    var allDay: Bool { get }
}

/// Pure date logic. All functions take a calendar so tests can pin a time zone.
enum DateLogic {
    static let calendar: Calendar = {
        var c = Calendar(identifier: .gregorian)
        c.firstWeekday = 2
        c.locale = Locale(identifier: "en_US_POSIX")
        return c
    }()

    static func startOfDay(_ d: Date, calendar cal: Calendar = calendar) -> Date {
        cal.startOfDay(for: d)
    }

    static func addDays(_ n: Int, to d: Date, calendar cal: Calendar = calendar) -> Date {
        cal.date(byAdding: .day, value: n, to: d) ?? d
    }

    static func isSameDay(_ a: Date, _ b: Date, calendar cal: Calendar = calendar) -> Bool {
        cal.isDate(a, inSameDayAs: b)
    }

    /// Monday of the week containing `d`.
    static func startOfWeek(containing d: Date, calendar cal: Calendar = calendar) -> Date {
        let sod = cal.startOfDay(for: d)
        let weekday = cal.component(.weekday, from: sod) // 1 = Sunday
        let offset = (weekday + 5) % 7                   // Monday -> 0, Sunday -> 6
        return cal.date(byAdding: .day, value: -offset, to: sod) ?? sod
    }

    static func startOfMonth(containing d: Date, calendar cal: Calendar = calendar) -> Date {
        cal.date(from: cal.dateComponents([.year, .month], from: d)) ?? cal.startOfDay(for: d)
    }

    /// Whole weeks (Monday first) that cover the month containing `d`; 28 to 42 days.
    static func monthGrid(containing d: Date, calendar cal: Calendar = calendar) -> [Date] {
        let first = startOfMonth(containing: d, calendar: cal)
        let days = cal.range(of: .day, in: .month, for: first)?.count ?? 30
        let start = startOfWeek(containing: first, calendar: cal)
        let offset = cal.dateComponents([.day], from: start, to: first).day ?? 0
        let rows = (offset + days + 6) / 7
        return (0..<(rows * 7)).map { addDays($0, to: start, calendar: cal) }
    }

    /// Does an event cover any part of the calendar day `day`?
    static func occurs(start: Date, end: Date, allDay: Bool, on day: Date, calendar cal: Calendar = calendar) -> Bool {
        let dayStart = cal.startOfDay(for: day)
        let dayEnd = addDays(1, to: dayStart, calendar: cal)
        if allDay {
            let first = cal.startOfDay(for: start)
            let last = addDays(1, to: cal.startOfDay(for: end), calendar: cal)
            return dayStart >= first && dayStart < last
        }
        return start < dayEnd && (end > dayStart || start >= dayStart)
    }

    static func occurs<E: Schedulable>(_ e: E, on day: Date, calendar cal: Calendar = calendar) -> Bool {
        occurs(start: e.start, end: e.end, allDay: e.allDay, on: day, calendar: cal)
    }

    /// Start time for a new event: the next whole hour after `now`, on `day`.
    static func newEventStart(on day: Date, now: Date, calendar cal: Calendar = calendar) -> Date {
        let hourStart = cal.dateInterval(of: .hour, for: now)?.start ?? now
        let nextHour = cal.date(byAdding: .hour, value: 1, to: hourStart) ?? now
        let hour = cal.component(.hour, from: nextHour)
        return cal.date(bySettingHour: hour, minute: 0, second: 0, of: cal.startOfDay(for: day)) ?? nextHour
    }

    // MARK: Upcoming / past (home, 2.0)

    /// End of an event for "is it over yet": all-day events last until the end of their last day.
    static func effectiveEnd<E: Schedulable>(_ e: E, calendar cal: Calendar = calendar) -> Date {
        e.allDay ? addDays(1, to: cal.startOfDay(for: e.end), calendar: cal) : e.end
    }

    static func isUpcoming<E: Schedulable>(_ e: E, now: Date, calendar cal: Calendar = calendar) -> Bool {
        effectiveEnd(e, calendar: cal) > now
    }

    /// A timed event that has started and not yet ended.
    static func isLive<E: Schedulable>(_ e: E, now: Date) -> Bool {
        !e.allDay && e.start <= now && now < e.end
    }

    /// Upcoming events by start time (earliest first); past events with the latest finish first.
    static func partition<E: Schedulable>(_ events: [E], now: Date,
                                          calendar cal: Calendar = calendar) -> (upcoming: [E], past: [E]) {
        let upcoming = events
            .filter { isUpcoming($0, now: now, calendar: cal) }
            .sorted {
                $0.start != $1.start ? $0.start < $1.start
                    : effectiveEnd($0, calendar: cal) < effectiveEnd($1, calendar: cal)
            }
        let past = events
            .filter { !isUpcoming($0, now: now, calendar: cal) }
            .sorted { effectiveEnd($0, calendar: cal) > effectiveEnd($1, calendar: cal) }
        return (upcoming, past)
    }

    /// Main card: the timed event in progress that started first, otherwise the first upcoming one.
    /// `upcoming` must already be sorted. The hero is removed from `rest`.
    static func splitHero<E: Schedulable>(upcoming: [E], now: Date) -> (hero: E?, rest: [E]) {
        guard !upcoming.isEmpty else { return (nil, []) }
        let index = upcoming.firstIndex { isLive($0, now: now) } ?? 0
        var rest = upcoming
        let hero = rest.remove(at: index)
        return (hero, rest)
    }

    static func dayDifference(from a: Date, to b: Date, calendar cal: Calendar = calendar) -> Int {
        cal.dateComponents([.day], from: cal.startOfDay(for: a), to: cal.startOfDay(for: b)).day ?? 0
    }

    /// `30 min left`, `in 25 min`, `in 2 h 15 min`, `Today`, `Tomorrow`, `in 5 days`.
    static func relativeText<E: Schedulable>(_ e: E, now: Date, calendar cal: Calendar = calendar) -> String {
        if isLive(e, now: now) {
            return Fmt.left(max(Int((e.end.timeIntervalSince(now) / 60).rounded(.up)), 1))
        }
        let days = dayDifference(from: now, to: e.start, calendar: cal)
        if e.allDay {
            return days <= 0 ? "Today" : days == 1 ? "Tomorrow" : "in \(days) days"
        }
        if days <= 0 {
            return Fmt.until(max(Int((e.start.timeIntervalSince(now) / 60).rounded(.up)), 1))
        }
        return days == 1 ? "Tomorrow" : "in \(days) days"
    }

    /// Main-card date line: `Today · 09:00 - 10:12`, `Tomorrow · …`, `Tuesday, 8 December · …`.
    static func heroDateLine<E: Schedulable>(_ e: E, now: Date, calendar cal: Calendar = calendar) -> String {
        let day = max(cal.startOfDay(for: e.start), cal.startOfDay(for: now))
        let diff = dayDifference(from: now, to: day, calendar: cal)
        let word = diff <= 0 ? "Today" : diff == 1 ? "Tomorrow" : Fmt.headerDate.string(from: day)
        return "\(word) · \(Fmt.timeRange(e))"
    }

    /// Past list third line, by the day the event ended: `Today`, `Yesterday`, `3 days ago`.
    static func pastText<E: Schedulable>(_ e: E, now: Date, calendar cal: Calendar = calendar) -> String {
        let days = dayDifference(from: e.end, to: now, calendar: cal)
        return days <= 0 ? "Today" : days == 1 ? "Yesterday" : "\(days) days ago"
    }
}
