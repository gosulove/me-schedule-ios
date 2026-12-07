import Foundation

struct ReminderInput {
    let id: UUID
    let title: String
    let start: Date
    var hasDate: Bool = true
    var hasTime: Bool = true
    var createdAt: Date = Date(timeIntervalSince1970: 0)
    var doneAt: Date? = nil
    var urgent: Bool = false
    let reminder: ReminderOption
    let repeatCount: Int
    let location: String
}

extension ReminderInput: Schedulable {}

extension ReminderInput {
    init(_ e: Event) {
        self.init(id: e.uid, title: e.title, start: e.start, hasDate: e.hasDate, hasTime: e.hasTime,
                  createdAt: e.createdAt, doneAt: e.doneAt, urgent: e.urgent, reminder: e.reminder, repeatCount: e.repeatCount, location: e.location)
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

    /// 2.4: an Urgent event with a date and time asks again every 30 minutes from its start time until Done.
    static let urgentInterval: TimeInterval = 30 * 60
    /// Only the next 8 asks (about 4 hours) are scheduled; the app tops them up whenever it syncs.
    static let urgentAhead = 8

    /// The next `count` ask-again times: start + k x 30 min that are later than `now`, skipping times
    /// in `skipping` (an ordinary reminder already rings then).
    static func urgentFireDates(start: Date, now: Date, count: Int = urgentAhead, skipping: [Date] = []) -> [Date] {
        var k = start > now ? 0 : Int((now.timeIntervalSince(start) / urgentInterval).rounded(.down)) + 1
        var out: [Date] = []
        while out.count < count {
            let fire = start.addingTimeInterval(Double(k) * urgentInterval)
            if fire > now, !skipping.contains(fire) { out.append(fire) }
            k += 1
        }
        return out
    }

    /// "Overdue · 09:00", plus the location when there is one.
    static func urgentBody(start: Date, location: String) -> String {
        let t = "Overdue · \(Fmt.time.string(from: start))"
        return location.isEmpty ? t : "\(t) · \(location)"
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
        for e in inputs where e.isTimed && e.doneAt == nil {   // Anytime (No date, Urgent too) and Done events never remind
            let body = body(start: e.start, location: e.location)
            let rings = fireDates(start: e.start, reminder: e.reminder, repeatCount: e.repeatCount)
            for (i, fire) in rings.enumerated() where fire > now {
                all.append(ReminderPlan(id: "\(e.id.uuidString)#\(i + 1)", fireDate: fire, title: e.title, body: body))
            }
            if e.urgent {
                let again = urgentBody(start: e.start, location: e.location)
                for (i, fire) in urgentFireDates(start: e.start, now: now, skipping: rings).enumerated() {
                    all.append(ReminderPlan(id: "\(e.id.uuidString)#u\(i + 1)", fireDate: fire, title: e.title, body: again))
                }
            }
        }
        return Array(all.sorted { $0.fireDate < $1.fireDate }.prefix(limit))
    }
}
