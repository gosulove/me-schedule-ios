import Foundation

struct ReminderInput {
    let id: UUID
    let title: String
    let start: Date
    var hasDate: Bool = true
    var hasTime: Bool = true
    var createdAt: Date = Date(timeIntervalSince1970: 0)
    var doneAt: Date? = nil
    let reminder: ReminderOption
    let repeatCount: Int
    let location: String
}

extension ReminderInput: Schedulable {}

extension ReminderInput {
    init(_ e: Event) {
        self.init(id: e.uid, title: e.title, start: e.start, hasDate: e.hasDate, hasTime: e.hasTime,
                  createdAt: e.createdAt, doneAt: e.doneAt, reminder: e.reminder, repeatCount: e.repeatCount, location: e.location)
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
    static let maxRepeat = 9
    /// Gap between repeated reminders.
    static let repeatInterval: TimeInterval = 5 * 60

    /// All ring times of one event: start - lead + (i - 1) x 5 min, i = 1...repeatCount.
    /// Includes times that have already passed; empty when the reminder is None.
    static func fireDates(start: Date, reminder: ReminderOption, repeatCount: Int) -> [Date] {
        guard let lead = reminder.leadTime else { return [] }
        let n = min(max(repeatCount, 1), maxRepeat)
        return (0..<n).map { start.addingTimeInterval(-lead + Double($0) * repeatInterval) }
    }

    /// "12:00 · Din Tai Fung" (start time, then location when there is one).
    static func body(start: Date, location: String) -> String {
        let t = Fmt.time.string(from: start)
        return location.isEmpty ? t : "\(t) · \(location)"
    }

    /// The notifications to keep pending: future ring times only, soonest first, at most `limit`
    /// (every repeat counts as one).
    static func plan(_ inputs: [ReminderInput], now: Date, limit: Int = pendingLimit) -> [ReminderPlan] {
        var all: [ReminderPlan] = []
        for e in inputs where e.isTimed && e.doneAt == nil {   // Anytime and Done events never remind
            let body = body(start: e.start, location: e.location)
            for (i, fire) in fireDates(start: e.start, reminder: e.reminder, repeatCount: e.repeatCount).enumerated()
            where fire > now {
                all.append(ReminderPlan(id: "\(e.id.uuidString)#\(i + 1)", fireDate: fire, title: e.title, body: body))
            }
        }
        return Array(all.sorted { $0.fireDate < $1.fireDate }.prefix(limit))
    }
}
