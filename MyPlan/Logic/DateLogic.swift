import Foundation

protocol Schedulable {
    var start: Date { get }
    var end: Date { get }
    var allDay: Bool { get }
}

enum RingKind { case live, next }

struct RingInfo<Item> {
    let kind: RingKind
    let item: Item
    /// Minutes left (live) or until start (next), rounded up.
    let minutes: Int
    /// 0...1 fill of the ring.
    let progress: Double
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

    static func weekDays(containing d: Date, calendar cal: Calendar = calendar) -> [Date] {
        let start = startOfWeek(containing: d, calendar: cal)
        return (0..<7).map { addDays($0, to: start, calendar: cal) }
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

    /// Ring card content for today's events: the event in progress (earliest start), else the next one.
    /// All-day events are ignored. Returns nil when nothing is left today.
    static func ringInfo<E: Schedulable>(events: [E], now: Date) -> RingInfo<E>? {
        let timed = events.filter { !$0.allDay }
        let live = timed.filter { $0.start <= now && now < $0.end }.min { $0.start < $1.start }
        if let live {
            let total = live.end.timeIntervalSince(live.start)
            let progress = total > 0 ? now.timeIntervalSince(live.start) / total : 0
            let minutes = Int((live.end.timeIntervalSince(now) / 60).rounded(.up))
            return RingInfo(kind: .live, item: live, minutes: max(minutes, 1), progress: min(max(progress, 0), 1))
        }
        let upcoming = timed.filter { $0.start > now }.min { $0.start < $1.start }
        if let next = upcoming {
            let minutes = Int((next.start.timeIntervalSince(now) / 60).rounded(.up))
            let progress = min(max(1 - Double(minutes) / 60, 0), 1)
            return RingInfo(kind: .next, item: next, minutes: max(minutes, 1), progress: progress)
        }
        return nil
    }
}
