import Foundation

protocol Schedulable {
    var start: Date { get }
    var hasDate: Bool { get }
    var hasTime: Bool { get }
    var createdAt: Date { get }
    var doneAt: Date? { get }
    var urgent: Bool { get }
}

extension Schedulable {
    /// A timed event has both a date and a time. Everything else is an Anytime event.
    var isTimed: Bool { hasDate && hasTime }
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

    /// Events belong to their start day only. Events without a date are in no month.
    static func occurs<E: Schedulable>(_ e: E, on day: Date, calendar cal: Calendar = calendar) -> Bool {
        e.hasDate && cal.isDate(e.start, inSameDayAs: day)
    }

    /// Start time for a new event: the next whole hour after `now`, on `day`.
    static func newEventStart(on day: Date, now: Date, calendar cal: Calendar = calendar) -> Date {
        let hourStart = cal.dateInterval(of: .hour, for: now)?.start ?? now
        let nextHour = cal.date(byAdding: .hour, value: 1, to: hourStart) ?? now
        let hour = cal.component(.hour, from: nextHour)
        return cal.date(bySettingHour: hour, minute: 0, second: 0, of: cal.startOfDay(for: day)) ?? nextHour
    }

    // MARK: Urgent / upcoming / past (home)

    /// 2.4: an Urgent event that is not done sits in the pinned red card, whatever its date.
    static func isUrgentActive<E: Schedulable>(_ e: E) -> Bool { e.urgent && e.doneAt == nil }

    /// Home timed list: not done, not urgent, has a date and time, and the start is later than now.
    static func isUpcoming<E: Schedulable>(_ e: E, now: Date) -> Bool {
        !e.urgent && e.doneAt == nil && e.isTimed && e.start > now
    }

    /// Past: pressed Done, or a timed (non-urgent) event whose start time has come.
    /// An Urgent event only enters Past through Done.
    static func isPast<E: Schedulable>(_ e: E, now: Date) -> Bool {
        e.doneAt != nil || (!e.urgent && e.isTimed && e.start <= now)
    }

    /// When an event entered Past: its Done time, else its start time.
    static func pastSince<E: Schedulable>(_ e: E) -> Date { e.doneAt ?? e.start }

    /// Four homes for an event: pinned Urgent, upcoming timed events (earliest first), Anytime
    /// (not done, No date; oldest created first) and Past (newest arrival first). Ties are ordered by creation time.
    /// Urgent order: overdue (earliest start first), then future (earliest first), then No date (oldest created first).
    static func partition<E: Schedulable>(_ events: [E], now: Date)
        -> (urgent: [E], upcoming: [E], past: [E], anytime: [E]) {
        let urgent = events.filter { isUrgentActive($0) }.sorted { urgentBefore($0, $1, now: now) }
        let upcoming = events.filter { isUpcoming($0, now: now) }
            .sorted { $0.start != $1.start ? $0.start < $1.start : $0.createdAt < $1.createdAt }
        let past = events.filter { isPast($0, now: now) }
            .sorted { pastSince($0) != pastSince($1) ? pastSince($0) > pastSince($1) : $0.createdAt < $1.createdAt }
        let anytime = events.filter { !isUrgentActive($0) && !isUpcoming($0, now: now) && !isPast($0, now: now) }
            .sorted { $0.createdAt < $1.createdAt }
        return (urgent, upcoming, past, anytime)
    }

    private static func urgentRank<E: Schedulable>(_ e: E, now: Date) -> Int {
        !e.isTimed ? 2 : (e.start <= now ? 0 : 1)
    }

    private static func urgentBefore<E: Schedulable>(_ a: E, _ b: E, now: Date) -> Bool {
        let ra = urgentRank(a, now: now), rb = urgentRank(b, now: now)
        if ra != rb { return ra < rb }
        if ra != 2, a.start != b.start { return a.start < b.start }
        return a.createdAt < b.createdAt
    }

    /// The events that share the first start time (to the minute), and the rest.
    /// `upcoming` must already be sorted. One event in `group` = the single main card.
    static func nextGroup<E: Schedulable>(upcoming: [E], calendar cal: Calendar = calendar) -> (group: [E], rest: [E]) {
        guard let first = upcoming.first else { return ([], []) }
        func minute(_ d: Date) -> Int { Int((d.timeIntervalSinceReferenceDate / 60).rounded(.down)) }
        let m = minute(first.start)
        let group = upcoming.filter { minute($0.start) == m }
        return (group, Array(upcoming.dropFirst(group.count)))
    }

    static func dayDifference(from a: Date, to b: Date, calendar cal: Calendar = calendar) -> Int {
        cal.dateComponents([.day], from: cal.startOfDay(for: a), to: cal.startOfDay(for: b)).day ?? 0
    }

    /// `in 25 min`, `in 2 h 15 min`, `Tomorrow`, `in 5 days`.
    static func relativeText<E: Schedulable>(_ e: E, now: Date, calendar cal: Calendar = calendar) -> String {
        let days = dayDifference(from: now, to: e.start, calendar: cal)
        if days <= 0 {
            return Fmt.until(max(Int((e.start.timeIntervalSince(now) / 60).rounded(.up)), 1))
        }
        return days == 1 ? "Tomorrow" : "in \(days) days"
    }

    /// Main-card date line: `Today · 09:00`, `Tomorrow · …`, `Tuesday, 8 December · …`.
    static func heroDateLine<E: Schedulable>(_ e: E, now: Date, calendar cal: Calendar = calendar) -> String {
        let diff = dayDifference(from: now, to: e.start, calendar: cal)
        let word = diff <= 0 ? "Today" : diff == 1 ? "Tomorrow" : Fmt.headerDate.string(from: e.start)
        return "\(word) · \(Fmt.time.string(from: e.start))"
    }

    /// `Today`, `Yesterday`, `3 days ago` for a date seen from `now`.
    static func agoText(_ date: Date, now: Date, calendar cal: Calendar = calendar) -> String {
        let days = dayDifference(from: date, to: now, calendar: cal)
        return days <= 0 ? "Today" : days == 1 ? "Yesterday" : "\(days) days ago"
    }

    /// Past list third line: the Done day for finished events (shown as `✓ Done · Today`),
    /// otherwise the start day.
    static func pastText<E: Schedulable>(_ e: E, now: Date, calendar cal: Calendar = calendar) -> String {
        agoText(e.doneAt ?? e.start, now: now, calendar: cal)
    }

    // MARK: Urgent card texts (2.4)

    /// `Wed 9 Dec`, with the year when it is not this year (`Wed 9 Dec 2027`).
    private static func dayWord(_ date: Date, now: Date, calendar cal: Calendar) -> String {
        var s = Fmt.shortDate.string(from: date)
        if cal.component(.year, from: date) != cal.component(.year, from: now) {
            s += " \(cal.component(.year, from: date))"
        }
        return s
    }

    /// Status line on the red card. One Urgent event: `Overdue · was Today 09:00`, `Today 21:00 · in 2 h`,
    /// `Tomorrow 09:00`, `Wed 9 Dec 09:00`, `No date`. With several (`short`): `Overdue`, `Today 21:00`,
    /// `Tomorrow`, `Wed 9 Dec`, `No date`.
    static func urgentStatus<E: Schedulable>(_ e: E, now: Date, short: Bool, calendar cal: Calendar = calendar) -> String {
        guard e.isTimed else { return "No date" }
        let time = Fmt.time.string(from: e.start)
        if e.start <= now {
            if short { return "Overdue" }
            let back = dayDifference(from: e.start, to: now, calendar: cal)
            let word = back <= 0 ? "Today" : back == 1 ? "Yesterday" : dayWord(e.start, now: now, calendar: cal)
            return "Overdue · was \(word) \(time)"
        }
        let ahead = dayDifference(from: now, to: e.start, calendar: cal)
        if ahead <= 0 {
            let minutes = max(Int((e.start.timeIntervalSince(now) / 60).rounded(.up)), 1)
            return short ? "Today \(time)" : "Today \(time) · \(Fmt.until(minutes))"
        }
        if ahead == 1 { return short ? "Tomorrow" : "Tomorrow \(time)" }
        let word = dayWord(e.start, now: now, calendar: cal)
        return short ? word : "\(word) \(time)"
    }
}
