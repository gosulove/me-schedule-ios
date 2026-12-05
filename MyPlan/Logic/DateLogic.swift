import Foundation

protocol Schedulable {
    var start: Date { get }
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

    /// Events belong to their start day only.
    static func occurs<E: Schedulable>(_ e: E, on day: Date, calendar cal: Calendar = calendar) -> Bool {
        cal.isDate(e.start, inSameDayAs: day)
    }

    /// Start time for a new event: the next whole hour after `now`, on `day`.
    static func newEventStart(on day: Date, now: Date, calendar cal: Calendar = calendar) -> Date {
        let hourStart = cal.dateInterval(of: .hour, for: now)?.start ?? now
        let nextHour = cal.date(byAdding: .hour, value: 1, to: hourStart) ?? now
        let hour = cal.component(.hour, from: nextHour)
        return cal.date(bySettingHour: hour, minute: 0, second: 0, of: cal.startOfDay(for: day)) ?? nextHour
    }

    // MARK: Upcoming / past (home, 2.1)

    /// An event stays on the home page for this long after it starts.
    static let liveDuration: TimeInterval = 3600

    /// When the event moves to Past.
    static func pastTime<E: Schedulable>(_ e: E) -> Date { e.start.addingTimeInterval(liveDuration) }

    /// Upcoming = start + 1 hour is later than now.
    static func isUpcoming<E: Schedulable>(_ e: E, now: Date) -> Bool { pastTime(e) > now }

    /// In progress: started, and less than 1 hour ago.
    static func isLive<E: Schedulable>(_ e: E, now: Date) -> Bool { e.start <= now && now < pastTime(e) }

    /// Upcoming by start time (earliest first); past with the latest start first.
    static func partition<E: Schedulable>(_ events: [E], now: Date) -> (upcoming: [E], past: [E]) {
        let upcoming = events.filter { isUpcoming($0, now: now) }.sorted { $0.start < $1.start }
        let past = events.filter { !isUpcoming($0, now: now) }.sorted { $0.start > $1.start }
        return (upcoming, past)
    }

    /// Main card: the live event that started first, otherwise the first upcoming one.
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

    /// `Just now`, `12 min ago`, `in 25 min`, `in 2 h 15 min`, `Tomorrow`, `in 5 days`.
    static func relativeText<E: Schedulable>(_ e: E, now: Date, calendar cal: Calendar = calendar) -> String {
        if isLive(e, now: now) {
            let minutes = Int(now.timeIntervalSince(e.start) / 60)
            return minutes < 1 ? "Just now" : Fmt.ago(minutes)
        }
        let days = dayDifference(from: now, to: e.start, calendar: cal)
        if days <= 0 {
            return Fmt.until(max(Int((e.start.timeIntervalSince(now) / 60).rounded(.up)), 1))
        }
        return days == 1 ? "Tomorrow" : "in \(days) days"
    }

    /// Main-card date line: `Today · 09:00`, `Tomorrow · …`, `Tuesday, 8 December · …`.
    /// (An event that started before midnight and is still live says `Yesterday`.)
    static func heroDateLine<E: Schedulable>(_ e: E, now: Date, calendar cal: Calendar = calendar) -> String {
        let diff = dayDifference(from: now, to: e.start, calendar: cal)
        let word = diff == 0 ? "Today" : diff == 1 ? "Tomorrow" : diff == -1 ? "Yesterday" : Fmt.headerDate.string(from: e.start)
        return "\(word) · \(Fmt.time.string(from: e.start))"
    }

    /// Past list third line, by the start date: `Today`, `Yesterday`, `3 days ago`.
    static func pastText<E: Schedulable>(_ e: E, now: Date, calendar cal: Calendar = calendar) -> String {
        let days = dayDifference(from: e.start, to: now, calendar: cal)
        return days <= 0 ? "Today" : days == 1 ? "Yesterday" : "\(days) days ago"
    }
}
