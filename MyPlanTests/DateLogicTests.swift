import XCTest
@testable import MyPlan

private struct Slot: Schedulable {
    var start: Date
    var hasDate: Bool = true
    var hasTime: Bool = true
    var createdAt: Date = Date(timeIntervalSince1970: 0)
    var doneAt: Date? = nil
    var urgent: Bool = false
}

final class DateLogicTests: XCTestCase {
    private var cal: Calendar = {
        var c = Calendar(identifier: .gregorian)
        c.firstWeekday = 2
        c.timeZone = TimeZone(identifier: "UTC")!
        return c
    }()

    private func d(_ y: Int, _ m: Int, _ day: Int, _ h: Int = 0, _ min: Int = 0) -> Date {
        cal.date(from: DateComponents(year: y, month: m, day: day, hour: h, minute: min))!
    }

    func testWeekStartsOnMonday() {
        XCTAssertEqual(DateLogic.startOfWeek(containing: d(2026, 12, 4, 9), calendar: cal), d(2026, 11, 30))
        XCTAssertEqual(DateLogic.startOfWeek(containing: d(2026, 12, 6, 23), calendar: cal), d(2026, 11, 30))
        XCTAssertEqual(DateLogic.startOfWeek(containing: d(2026, 11, 30), calendar: cal), d(2026, 11, 30))
    }

    func testEventBelongsToStartDayOnly() {
        let night = Slot(start: d(2026, 12, 4, 23, 30))
        XCTAssertTrue(DateLogic.occurs(night, on: d(2026, 12, 4), calendar: cal))
        XCTAssertFalse(DateLogic.occurs(night, on: d(2026, 12, 5), calendar: cal))
    }

    func testNewEventStartIsNextWholeHour() {
        XCTAssertEqual(DateLogic.newEventStart(on: d(2026, 12, 4), now: d(2026, 12, 4, 9, 42), calendar: cal), d(2026, 12, 4, 10))
        XCTAssertEqual(DateLogic.newEventStart(on: d(2026, 12, 4), now: d(2026, 12, 4, 10, 0), calendar: cal), d(2026, 12, 4, 11))
        XCTAssertEqual(DateLogic.newEventStart(on: d(2026, 12, 9), now: d(2026, 12, 4, 9, 42), calendar: cal), d(2026, 12, 9, 10))
    }

    // MARK: Past rule (2.1.1): the start time itself

    func testUpcomingAndPastSplit() {
        let now = d(2026, 12, 4, 9, 42)
        let startsNow = Slot(start: now)                          // at the start time -> already past
        let justStarted = Slot(start: d(2026, 12, 4, 9, 41))
        let inOneMinute = Slot(start: d(2026, 12, 4, 9, 43))
        let later = Slot(start: d(2026, 12, 4, 12))
        let longAgo = Slot(start: d(2026, 12, 1, 10))
        let parts = DateLogic.partition([later, longAgo, justStarted, startsNow, inOneMinute], now: now)
        XCTAssertEqual(parts.upcoming.map(\.start), [inOneMinute.start, later.start])
        // Latest start first.
        XCTAssertEqual(parts.past.map(\.start), [startsNow.start, justStarted.start, longAgo.start])
        XCTAssertFalse(DateLogic.isUpcoming(startsNow, now: now))
        XCTAssertTrue(DateLogic.isUpcoming(inOneMinute, now: now))
        // An event moved into the future comes back from Past.
        XCTAssertTrue(DateLogic.isUpcoming(Slot(start: d(2026, 12, 4, 9, 41)), now: d(2026, 12, 4, 9, 0)))
    }

    func testThreeHomes() {
        let now = d(2026, 12, 4, 9, 42)
        let noDate = Slot(start: Date(timeIntervalSince1970: 0), hasDate: false, hasTime: false, createdAt: Date(timeIntervalSince1970: 5))
        let noDate2 = Slot(start: Date(timeIntervalSince1970: 0), hasDate: false, hasTime: false, createdAt: Date(timeIntervalSince1970: 3))
        let timed = Slot(start: d(2026, 12, 4, 12))
        let elapsed = Slot(start: d(2026, 12, 4, 8))
        let doneEarly = Slot(start: d(2026, 12, 10, 9), doneAt: d(2026, 12, 4, 9, 30))   // done before its start
        let doneAnytime = Slot(start: Date(timeIntervalSince1970: 0), hasDate: false, hasTime: false, doneAt: d(2026, 12, 3, 10))
        let doneElapsed = Slot(start: d(2026, 12, 1, 10), doneAt: d(2026, 12, 1, 10, 30))
        let parts = DateLogic.partition([noDate, timed, elapsed, doneEarly, noDate2, doneAnytime, doneElapsed], now: now)
        XCTAssertEqual(parts.upcoming.map(\.start), [timed.start])
        // Anytime: not done and No date, oldest created first.
        XCTAssertEqual(parts.anytime.map(\.createdAt), [noDate2.createdAt, noDate.createdAt])
        // Past: newest arrival first (Done time for finished events, start time for elapsed ones).
        XCTAssertEqual(parts.past.count, 4)
        XCTAssertEqual(parts.past.map { DateLogic.pastSince($0) },
                       [doneEarly.doneAt!, elapsed.start, doneAnytime.doneAt!, doneElapsed.doneAt!])
        // A done event never counts as upcoming, even with a future start.
        XCTAssertFalse(DateLogic.isUpcoming(doneEarly, now: now))
        XCTAssertTrue(DateLogic.isPast(doneEarly, now: now))
        // No date stays Anytime for ever.
        XCTAssertEqual(DateLogic.partition([noDate], now: d(2027, 12, 1)).anytime.count, 1)
        // The date of a No date event never reaches a month.
        XCTAssertFalse(DateLogic.occurs(noDate, on: d(1970, 1, 1), calendar: cal))
        XCTAssertTrue(DateLogic.occurs(doneEarly, on: d(2026, 12, 10, 15), calendar: cal))   // done events stay in the month
    }

    func testSameTimeGroup() {
        let a = Slot(start: d(2026, 12, 4, 12), createdAt: Date(timeIntervalSince1970: 1))
        let b = Slot(start: d(2026, 12, 4, 12), createdAt: Date(timeIntervalSince1970: 2))
        let c = Slot(start: d(2026, 12, 4, 12), createdAt: Date(timeIntervalSince1970: 3))
        let nextMinute = Slot(start: d(2026, 12, 4, 12, 1))
        let later = Slot(start: d(2026, 12, 5, 9))
        let now = d(2026, 12, 4, 9, 42)
        // Sorted by start, then creation order.
        let parts = DateLogic.partition([later, c, nextMinute, a, b], now: now)
        XCTAssertEqual(parts.upcoming.map(\.createdAt), [a, b, c].map(\.createdAt) + [nextMinute.createdAt, later.createdAt])
        let g = DateLogic.nextGroup(upcoming: parts.upcoming)
        XCTAssertEqual(g.group.map(\.createdAt), [a, b, c].map(\.createdAt))
        XCTAssertEqual(g.rest.map(\.start), [nextMinute.start, later.start])
        // Seconds inside the same minute still group; a single event is a group of one.
        let sec = Slot(start: d(2026, 12, 4, 12).addingTimeInterval(30))
        XCTAssertEqual(DateLogic.nextGroup(upcoming: [a, sec]).group.count, 2)
        XCTAssertEqual(DateLogic.nextGroup(upcoming: [nextMinute, later]).group.count, 1)
        XCTAssertTrue(DateLogic.nextGroup(upcoming: [Slot]()).group.isEmpty)
    }

    func testRelativeText() {
        let now = d(2026, 12, 4, 9, 42)
        func rel(_ s: Slot) -> String { DateLogic.relativeText(s, now: now, calendar: cal) }
        XCTAssertEqual(rel(Slot(start: d(2026, 12, 4, 9, 43))), "in 1 min")
        XCTAssertEqual(rel(Slot(start: d(2026, 12, 4, 10))), "in 18 min")
        XCTAssertEqual(rel(Slot(start: d(2026, 12, 4, 12))), "in 2 h 18 min")
        XCTAssertEqual(rel(Slot(start: d(2026, 12, 4, 11, 42))), "in 2 h")
        XCTAssertEqual(rel(Slot(start: d(2026, 12, 5, 8))), "Tomorrow")
        XCTAssertEqual(rel(Slot(start: d(2026, 12, 9, 15, 30))), "in 5 days")
    }

    func testPastTextAndHeroLine() {
        let now = d(2026, 12, 4, 9, 42)
        func past(_ s: Slot) -> String { DateLogic.pastText(s, now: now, calendar: cal) }
        XCTAssertEqual(past(Slot(start: d(2026, 12, 4, 7))), "Today")
        XCTAssertEqual(past(Slot(start: d(2026, 12, 3, 20))), "Yesterday")
        XCTAssertEqual(past(Slot(start: d(2026, 12, 1, 10))), "3 days ago")
        // Finished events count from the Done day.
        XCTAssertEqual(past(Slot(start: d(2026, 12, 9, 10), doneAt: d(2026, 12, 3, 8))), "Yesterday")
        XCTAssertEqual(Fmt.blockLine(Slot(start: d(2026, 12, 7, 8)), trailing: "Tomorrow", now: now, calendar: cal), "Mon 08:00 · Tomorrow")
        XCTAssertEqual(Fmt.blockLine(Slot(start: d(2027, 1, 4, 8)), trailing: "in 31 days", now: now, calendar: cal), "Mon 08:00 2027 · in 31 days")
        XCTAssertEqual(DateLogic.heroDateLine(Slot(start: d(2026, 12, 4, 9)), now: now, calendar: cal), "Today · 09:00")
        XCTAssertEqual(DateLogic.heroDateLine(Slot(start: d(2026, 12, 5, 9)), now: now, calendar: cal), "Tomorrow · 09:00")
        XCTAssertEqual(DateLogic.heroDateLine(Slot(start: d(2026, 12, 8, 9)), now: now, calendar: cal), "Tuesday, 8 December · 09:00")
    }

    func testMonthGrid() {
        let dec = DateLogic.monthGrid(containing: d(2026, 12, 15), calendar: cal)
        XCTAssertEqual(dec.count, 35)
        XCTAssertEqual(dec.first, d(2026, 11, 30))
        XCTAssertEqual(dec.last, d(2027, 1, 3))
        XCTAssertEqual(DateLogic.monthGrid(containing: d(2027, 2, 10), calendar: cal).count, 28)
        XCTAssertEqual(DateLogic.monthGrid(containing: d(2026, 8, 10), calendar: cal).count, 42)
    }

    func testFormatting() {
                XCTAssertEqual(Fmt.until(18), "in 18 min")
        XCTAssertEqual(Fmt.until(135), "in 2 h 15 min")
        XCTAssertEqual(Fmt.repeatLabel(1), "1 time")
        XCTAssertEqual(Fmt.repeatLabel(3), "3 times")
        let now = d(2026, 12, 4, 9)
        XCTAssertEqual(Fmt.pickerDate(d(2026, 12, 4), now: now, calendar: cal), "4 Dec")
        XCTAssertEqual(Fmt.pickerDate(d(2027, 1, 9), now: now, calendar: cal), "9 Jan 2027")
    }

    // MARK: Reminders (2.1)

    func testReminderFireDatesWithRepeat() {
        let start = d(2026, 12, 4, 12)
        XCTAssertEqual(Reminders.fireDates(start: start, reminder: .oneHour, repeatCount: 1), [d(2026, 12, 4, 11)])
        XCTAssertEqual(Reminders.fireDates(start: start, reminder: .tenMinutes, repeatCount: 3),
                       [d(2026, 12, 4, 11, 50), d(2026, 12, 4, 11, 55), d(2026, 12, 4, 12)])
        // Rings after the start time too, 5 minutes apart.
        XCTAssertEqual(Reminders.fireDates(start: start, reminder: .tenMinutes, repeatCount: 9).last, d(2026, 12, 4, 12, 30))
        XCTAssertEqual(Reminders.fireDates(start: start, reminder: .thirtyMinutes, repeatCount: 2),
                       [d(2026, 12, 4, 11, 30), d(2026, 12, 4, 11, 35)])
        XCTAssertTrue(Reminders.fireDates(start: start, reminder: .none, repeatCount: 5).isEmpty)
        // Out-of-range counts are clamped to 1...9.
        XCTAssertEqual(Reminders.fireDates(start: start, reminder: .oneHour, repeatCount: 0).count, 1)
        XCTAssertEqual(Reminders.fireDates(start: start, reminder: .oneHour, repeatCount: 20).count, 9)
        XCTAssertEqual(ReminderOption.defaultOption, .oneHour)
    }

    private func input(_ start: Date, _ r: ReminderOption = .oneHour, repeats: Int = 1, loc: String = "") -> ReminderInput {
        ReminderInput(id: UUID(), title: "e", start: start, reminder: r, repeatCount: repeats, location: loc)
    }

    func testPlanSkipsPastTimesButKeepsLaterRepeats() {
        let now = d(2026, 12, 4, 9, 42)
        // 10 min before, 3 times, start 09:50: rings 09:40 (passed), 09:45, 09:50.
        let e = input(d(2026, 12, 4, 9, 50), .tenMinutes, repeats: 3)
        let plan = Reminders.plan([e], now: now)
        XCTAssertEqual(plan.map(\.fireDate), [d(2026, 12, 4, 9, 45), d(2026, 12, 4, 9, 50)])
        XCTAssertEqual(plan.map(\.id), ["\(e.id.uuidString)#2", "\(e.id.uuidString)#3"])
        XCTAssertTrue(Reminders.plan([input(d(2026, 12, 4, 10), .thirtyMinutes)], now: now).isEmpty)
        XCTAssertTrue(Reminders.plan([input(d(2026, 12, 5, 10), .none, repeats: 4)], now: now).isEmpty)
    }

    func testUrgentStaysPinnedUntilDone() {
        let now = d(2026, 12, 4, 9, 42)
        let overdue = Slot(start: d(2026, 12, 4, 9), createdAt: Date(timeIntervalSince1970: 3), urgent: true)
        let older = Slot(start: d(2026, 12, 2, 20), createdAt: Date(timeIntervalSince1970: 9), urgent: true)
        let future = Slot(start: d(2026, 12, 9, 9), createdAt: Date(timeIntervalSince1970: 1), urgent: true)
        let noDate = Slot(start: Date(timeIntervalSince1970: 0), hasDate: false, hasTime: false,
                          createdAt: Date(timeIntervalSince1970: 2), urgent: true)
        let plain = Slot(start: d(2026, 12, 4, 12))
        var done = overdue
        done.doneAt = now
        let parts = DateLogic.partition([future, noDate, overdue, plain, older], now: now)
        // Overdue (earliest start first), future, then No date; none of them is upcoming, Past or Anytime.
        XCTAssertEqual(parts.urgent.map(\.createdAt),
                       [older.createdAt, overdue.createdAt, future.createdAt, noDate.createdAt])
        XCTAssertEqual(parts.upcoming.count, 1)
        XCTAssertTrue(parts.past.isEmpty)
        XCTAssertTrue(parts.anytime.isEmpty)
        // Hours later it is still pinned; only Done moves it to Past.
        XCTAssertEqual(DateLogic.partition([overdue], now: now.addingTimeInterval(86_400 * 3)).urgent.count, 1)
        let after = DateLogic.partition([done], now: now)
        XCTAssertTrue(after.urgent.isEmpty)
        XCTAssertEqual(after.past.count, 1)
        // Status texts.
        XCTAssertEqual(DateLogic.urgentStatus(overdue, now: now, short: false, calendar: cal), "Overdue · was Today 09:00")
        XCTAssertEqual(DateLogic.urgentStatus(older, now: now, short: false, calendar: cal), "Overdue · was Wed 2 Dec 20:00")
        XCTAssertEqual(DateLogic.urgentStatus(future, now: now, short: true, calendar: cal), "Wed 9 Dec")
        XCTAssertEqual(DateLogic.urgentStatus(noDate, now: now, short: false, calendar: cal), "No date")
    }

    func testUrgentRemindEvery30MinutesNext8() {
        let now = d(2026, 12, 4, 9, 42)
        func urgent(_ start: Date, _ reminder: ReminderOption = .none, location: String = "") -> ReminderInput {
            ReminderInput(id: UUID(), title: "Pay", start: start, urgent: true, reminder: reminder, repeatCount: 1, location: location)
        }
        // Started at 09:00: asks at 10:00, 10:30 ... 13:30 (8 times), even with Reminder None.
        let e = urgent(d(2026, 12, 4, 9), location: "Online")
        let plan = Reminders.plan([e], now: now)
        XCTAssertEqual(plan.count, 8)
        XCTAssertEqual(plan.first?.fireDate, d(2026, 12, 4, 10))
        XCTAssertEqual(plan.last?.fireDate, d(2026, 12, 4, 13, 30))
        XCTAssertEqual(plan.first?.body, "Overdue · 09:00 · Online")
        // Not started yet: the first ask is the start time itself; the ordinary reminder stays as well.
        let later = urgent(d(2026, 12, 4, 12), .oneHour)
        let times = Reminders.plan([later], now: now).map(\.fireDate)
        XCTAssertEqual(times.first, d(2026, 12, 4, 11))
        XCTAssertEqual(times.count, 9)
        XCTAssertEqual(times[1], d(2026, 12, 4, 12))
        // An ordinary ring at the start time is not doubled.
        let same = ReminderInput(id: UUID(), title: "Pay", start: d(2026, 12, 4, 12), urgent: true,
                                 reminder: .tenMinutes, repeatCount: 3, location: "")   // rings 11:50, 11:55, 12:00
        XCTAssertEqual(Reminders.plan([same], now: now).filter { $0.fireDate == d(2026, 12, 4, 12) }.count, 1)
        // No date or done: nothing. Ask-agains count against the 64 limit.
        var noDate = urgent(Date(timeIntervalSince1970: 0)); noDate.hasDate = false; noDate.hasTime = false
        var done = e; done.doneAt = now
        XCTAssertTrue(Reminders.plan([noDate, done], now: now).isEmpty)
        let many = (0..<10).map { _ in urgent(d(2026, 12, 4, 9)) }
        XCTAssertEqual(Reminders.plan(many, now: now).count, 64)
    }

    func testNoDateAndDoneEventsNeverRemind() {
        let now = d(2026, 12, 4, 9, 42)
        let noDate = ReminderInput(id: UUID(), title: "p", start: Date(timeIntervalSince1970: 0), hasDate: false, hasTime: false,
                                   reminder: .oneHour, repeatCount: 1, location: "")
        let done = ReminderInput(id: UUID(), title: "d", start: d(2026, 12, 11), doneAt: d(2026, 12, 4, 9),
                                 reminder: .oneHour, repeatCount: 3, location: "")
        XCTAssertTrue(Reminders.plan([noDate, done], now: now).isEmpty)
    }

    func testDoneCancelsAndUndoRestoresReminders() {
        let now = d(2026, 12, 4, 9, 42)
        var e = input(d(2026, 12, 10, 9), .tenMinutes, repeats: 3)
        XCTAssertEqual(Reminders.plan([e], now: now).count, 3)
        e.doneAt = now                                            // Done: nothing left to ring
        XCTAssertTrue(Reminders.plan([e], now: now).isEmpty)
        e.doneAt = nil                                            // Undo (start still ahead): all back
        XCTAssertEqual(Reminders.plan([e], now: now).count, 3)
    }

    func testPlanCapsAt64CountingEveryRepeat() {
        let now = d(2026, 12, 4, 9, 42)
        // 20 events x 9 rings = 180 notifications; only the nearest 64 are kept, in time order.
        let many = (0..<20).map { input(d(2026, 12, 10).addingTimeInterval(Double($0) * 7200), repeats: 9) }
        let capped = Reminders.plan(many, now: now)
        XCTAssertEqual(capped.count, 64)
        XCTAssertEqual(capped.map(\.fireDate), capped.map(\.fireDate).sorted())
        XCTAssertEqual(capped.first?.id, "\(many[0].id.uuidString)#1")
        // 64 rings = events 0...6 in full (63) plus the first ring of event 7.
        XCTAssertEqual(capped.last?.id, "\(many[7].id.uuidString)#1")
        XCTAssertEqual(Reminders.pendingLimit, 64)
    }

    func testReminderBodyHasTimeAndPlace() {
        let s = d(2026, 12, 4, 12)
        XCTAssertEqual(Reminders.body(start: s, location: "Din Tai Fung"), "12:00 · Din Tai Fung")
        XCTAssertEqual(Reminders.body(start: s, location: ""), "12:00")
    }
}
