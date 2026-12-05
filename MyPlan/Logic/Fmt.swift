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
    static let dayMonthTime = make("d MMM, HH:mm")

    static func timeRange<E: Schedulable>(_ e: E) -> String {
        if e.allDay { return "All day" }
        if DateLogic.isSameDay(e.start, e.end) {
            return "\(time.string(from: e.start)) - \(time.string(from: e.end))"
        }
        return "\(time.string(from: e.start)) - \(dayMonthTime.string(from: e.end))"
    }

    /// List card first line: `Fri 4 Dec · 12:00 - 13:30`.
    static func listLine<E: Schedulable>(_ e: E) -> String {
        "\(shortDate.string(from: e.start)) · \(timeRange(e))"
    }

    static func duration(_ minutes: Int) -> String {
        if minutes < 60 { return "\(minutes) min" }
        let h = minutes / 60, m = minutes % 60
        return m == 0 ? "\(h) h" : "\(h) h \(m) min"
    }

    static func left(_ minutes: Int) -> String { "\(duration(minutes)) left" }
    static func until(_ minutes: Int) -> String { "in \(duration(minutes))" }
}
