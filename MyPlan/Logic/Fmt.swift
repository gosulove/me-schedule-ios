import Foundation

/// English-only, 24-hour formatting.
enum Fmt {
    private static func make(_ format: String) -> DateFormatter {
        let f = DateFormatter()
        f.locale = Locale(identifier: "en_US_POSIX")
        f.dateFormat = format
        return f
    }

    static let time = make("HH:mm")
    static let headerDate = make("EEEE, d MMMM")
    static let weekday = make("EEE")
    static let dayNumber = make("d")
    static let monthTitle = make("MMMM yyyy")
    static let listDate = make("EEE, d MMMM")
    static let shortDate = make("EEE d MMM")

    static let monthShort = make("MMM")

    /// Date-block card second line: `Mon 08:00 · Tomorrow`. The year follows the time
    /// when the start is not in the current year (`Mon 08:00 2027 · in 30 days`).
    static func blockLine<E: Schedulable>(_ e: E, trailing: String, now: Date = AppClock.now(),
                                          calendar cal: Calendar = DateLogic.calendar) -> String {
        var line = "\(weekday.string(from: e.start)) \(time.string(from: e.start))"
        if cal.component(.year, from: e.start) != cal.component(.year, from: now) {
            line += " \(cal.component(.year, from: e.start))"
        }
        return "\(line) · \(trailing)"
    }

    private static let dayMonth = make("d MMM")
    private static let dayMonthYear = make("d MMM yyyy")

    /// Starts button: `4 Dec`, with the year when it is not this year.
    static func pickerDate(_ d: Date, now: Date = AppClock.now(), calendar cal: Calendar = DateLogic.calendar) -> String {
        cal.component(.year, from: d) == cal.component(.year, from: now)
            ? dayMonth.string(from: d) : dayMonthYear.string(from: d)
    }

    static func repeatLabel(_ n: Int) -> String { n == 1 ? "1 time" : "\(n) times" }

    static func duration(_ minutes: Int) -> String {
        if minutes < 60 { return "\(minutes) min" }
        let h = minutes / 60, m = minutes % 60
        return m == 0 ? "\(h) h" : "\(h) h \(m) min"
    }

    static func until(_ minutes: Int) -> String { "in \(duration(minutes))" }
}
