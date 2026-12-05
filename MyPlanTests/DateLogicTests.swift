import XCTest
@testable import MyPlan

private struct Slot: Schedulable {
    var start: Date
    var end: Date
    var allDay: Bool = false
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

    func testOccursOnDay() {
        let night = Slot(start: d(2026, 12, 4, 22), end: d(2026, 12, 5, 1))
        XCTAssertTrue(DateLogic.occurs(night, on: d(2026, 12, 4), calendar: cal))
        XCTAssertTrue(DateLogic.occurs(night, on: d(2026, 12, 5), calendar: cal))
        XCTAssertFalse(DateLogic.occurs(night, on: d(2026, 12, 6), calendar: cal))
        let endsAtMidnight = Slot(start: d(2026, 12, 4, 22), end: d(2026, 12, 5))
        XCTAssertFalse(DateLogic.occurs(endsAtMidnight, on: d(2026, 12, 5), calendar: cal))
        let multiDay = Slot(start: d(2026, 12, 4), end: d(2026, 12, 6), allDay: true)
        XCTAssertTrue(DateLogic.occurs(multiDay, on: d(2026, 12, 6, 15), calendar: cal))
        XCTAssertFalse(DateLogic.occurs(multiDay, on: d(2026, 12, 7), calendar: cal))
    }

    func testNewEventStartIsNextWholeHour() {
        XCTAssertEqual(DateLogic.newEventStart(on: d(2026, 12, 4), now: d(2026, 12, 4, 9, 42), calendar: cal), d(2026, 12, 4, 10))
        XCTAssertEqual(DateLogic.newEventStart(on: d(2026, 12, 4), now: d(2026, 12, 4, 10, 0), calendar: cal), d(2026, 12, 4, 11))
        XCTAssertEqual(DateLogic.newEventStart(on: d(2026, 12, 9), now: d(2026, 12, 4, 9, 42), calendar: cal), d(2026, 12, 9, 10))
    }

    // MARK: Upcoming / past, hero, relative text (home 2.0)

    private func slot(_ start: Date, _ end: Date, allDay: Bool = false) -> Slot {
        Slot(start: start, end: end, allDay: allDay)
    }

    func testUpcomingAndPastSplit() {
        let now = d(2026, 12, 4, 9, 42)
        let ended = slot(d(2026, 12, 4, 7), d(2026, 12, 4, 8))
        let live = slot(d(2026, 12, 4, 9), d(2026, 12, 4, 10, 12))
        let later = slot(d(2026, 12, 4, 12), d(2026, 12, 4, 13, 30))
        let allDayToday = slot(d(2026, 12, 4), d(2026, 12, 4), allDay: true)
        let allDayYesterday = slot(d(2026, 12, 3), d(2026, 12, 3), allDay: true)
        let longAgo = slot(d(2026, 12, 1, 10), d(2026, 12, 1, 11))
        let parts = DateLogic.partition([later, longAgo, allDayYesterday, live, allDayToday, ended], now: now, calendar: cal)
        // Earliest start first; the all-day event of today stays upcoming until the day ends.
        XCTAssertEqual(parts.upcoming.map(\.start), [allDayToday.start, live.start, later.start])
        // Most recently finished first.
        XCTAssertEqual(parts.past.map(\.start), [ended.start, allDayYesterday.start, longAgo.start])
        // At the exact end time an event is already past.
        XCTAssertFalse(DateLogic.isUpcoming(live, now: live.end, calendar: cal))
        // Multi-day events appear once.
        let trip = slot(d(2026, 12, 3, 20), d(2026, 12, 6, 8))
        XCTAssertEqual(DateLogic.partition([trip], now: now, calendar: cal).upcoming.count, 1)
    }

    func testHeroSelection() {
        let now = d(2026, 12, 4, 9, 42)
        let allDay = slot(d(2026, 12, 4), d(2026, 12, 4), allDay: true)
        let live1 = slot(d(2026, 12, 4, 9), d(2026, 12, 4, 10))
        let live2 = slot(d(2026, 12, 4, 9, 30), d(2026, 12, 4, 11))
        let later = slot(d(2026, 12, 4, 12), d(2026, 12, 4, 13))
        // Live event with the earliest start wins; all-day events are never "live".
        let a = DateLogic.splitHero(upcoming: [allDay, live1, live2, later], now: now)
        XCTAssertEqual(a.hero?.start, live1.start)
        XCTAssertEqual(a.rest.map(\.start), [allDay.start, live2.start, later.start])
        // Nothing live: the first upcoming event.
        let b = DateLogic.splitHero(upcoming: [later, slot(d(2026, 12, 5, 9), d(2026, 12, 5, 10))], now: now)
        XCTAssertEqual(b.hero?.start, later.start)
        XCTAssertEqual(b.rest.count, 1)
        XCTAssertNil(DateLogic.splitHero(upcoming: [Slot](), now: now).hero)
    }

    func testRelativeText() {
        let now = d(2026, 12, 4, 9, 42)
        func rel(_ s: Slot) -> String { DateLogic.relativeText(s, now: now, calendar: cal) }
        XCTAssertEqual(rel(slot(d(2026, 12, 4, 9), d(2026, 12, 4, 10, 12))), "30 min left")
        XCTAssertEqual(rel(slot(d(2026, 12, 4, 10), d(2026, 12, 4, 11))), "in 18 min")
        XCTAssertEqual(rel(slot(d(2026, 12, 4, 12), d(2026, 12, 4, 13, 30))), "in 2 h 18 min")
        XCTAssertEqual(rel(slot(d(2026, 12, 4, 11, 42), d(2026, 12, 4, 13))), "in 2 h")
        XCTAssertEqual(rel(slot(d(2026, 12, 5, 8), d(2026, 12, 5, 9))), "Tomorrow")
        XCTAssertEqual(rel(slot(d(2026, 12, 9, 15, 30), d(2026, 12, 9, 21, 30))), "in 5 days")
        XCTAssertEqual(rel(slot(d(2026, 12, 4), d(2026, 12, 4), allDay: true)), "Today")
        XCTAssertEqual(rel(slot(d(2026, 12, 5), d(2026, 12, 5), allDay: true)), "Tomorrow")
        XCTAssertEqual(rel(slot(d(2026, 12, 7), d(2026, 12, 7), allDay: true)), "in 3 days")
        // An all-day event that started earlier and is still running counts as today.
        XCTAssertEqual(rel(slot(d(2026, 12, 3), d(2026, 12, 5), allDay: true)), "Today")
    }

    func testPastTextAndHeroLine() {
        let now = d(2026, 12, 4, 9, 42)
        func past(_ s: Slot) -> String { DateLogic.pastText(s, now: now, calendar: cal) }
        XCTAssertEqual(past(slot(d(2026, 12, 4, 7), d(2026, 12, 4, 8))), "Today")
        XCTAssertEqual(past(slot(d(2026, 12, 3, 20), d(2026, 12, 3, 21))), "Yesterday")
        XCTAssertEqual(past(slot(d(2026, 12, 1, 10), d(2026, 12, 1, 11))), "3 days ago")
        XCTAssertEqual(past(slot(d(2026, 12, 3), d(2026, 12, 3), allDay: true)), "Yesterday")
        XCTAssertEqual(DateLogic.heroDateLine(slot(d(2026, 12, 4, 9), d(2026, 12, 4, 10, 12)), now: now, calendar: cal), "Today · 09:00 - 10:12")
        XCTAssertEqual(DateLogic.heroDateLine(slot(d(2026, 12, 5, 9), d(2026, 12, 5, 10)), now: now, calendar: cal), "Tomorrow · 09:00 - 10:00")
        XCTAssertEqual(DateLogic.heroDateLine(slot(d(2026, 12, 4), d(2026, 12, 4), allDay: true), now: now, calendar: cal), "Today · All day")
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
        XCTAssertEqual(Fmt.left(30), "30 min left")
        XCTAssertEqual(Fmt.until(18), "in 18 min")
        XCTAssertEqual(Fmt.until(135), "in 2 h 15 min")
        XCTAssertEqual(Fmt.until(120), "in 2 h")
    }

    func testReminderFireDates() {
        let start = d(2026, 12, 4, 12)
        XCTAssertEqual(Reminders.fireDate(start: start, allDay: false, reminder: .tenMinutes, calendar: cal), d(2026, 12, 4, 11, 50))
        XCTAssertEqual(Reminders.fireDate(start: start, allDay: false, reminder: .thirtyMinutes, calendar: cal), d(2026, 12, 4, 11, 30))
        XCTAssertEqual(Reminders.fireDate(start: start, allDay: false, reminder: .oneHour, calendar: cal), d(2026, 12, 4, 11))
        XCTAssertNil(Reminders.fireDate(start: start, allDay: false, reminder: .none, calendar: cal))
        // All-day: counted from 09:00 on the day.
        XCTAssertEqual(Reminders.fireDate(start: d(2026, 12, 9), allDay: true, reminder: .thirtyMinutes, calendar: cal), d(2026, 12, 9, 8, 30))
        XCTAssertEqual(Reminders.fireDate(start: d(2026, 12, 9), allDay: true, reminder: .oneHour, calendar: cal), d(2026, 12, 9, 8))
    }

    func testReminderPlanKeepsNearestFutureOnly() {
        let now = d(2026, 12, 4, 9, 42)
        func input(_ start: Date, _ r: ReminderOption = .thirtyMinutes, loc: String = "") -> ReminderInput {
            ReminderInput(id: UUID(), title: "e", start: start, end: start.addingTimeInterval(3600), allDay: false, reminder: r, location: loc)
        }
        let past = input(d(2026, 12, 4, 10))                       // fires 09:30, already passed
        let none = input(d(2026, 12, 5, 10), .none)
        let soon = input(d(2026, 12, 4, 12))
        let later = input(d(2026, 12, 6, 12))
        let plan = Reminders.plan([later, past, none, soon], now: now, calendar: cal)
        XCTAssertEqual(plan.map(\.id), [soon.id.uuidString, later.id.uuidString])

        let many = (0..<100).map { input(d(2026, 12, 10).addingTimeInterval(Double($0) * 7200)) }
        let capped = Reminders.plan(many, now: now, calendar: cal)
        XCTAssertEqual(capped.count, 64)
        XCTAssertEqual(capped.map(\.fireDate), capped.map(\.fireDate).sorted())
        XCTAssertEqual(capped.first?.id, many[0].id.uuidString)
    }

    func testReminderBodyHasTimeAndPlace() {
        let s = d(2026, 12, 4, 12)
        let e = ReminderInput(id: UUID(), title: "Lunch", start: s, end: d(2026, 12, 4, 13, 30), allDay: false, reminder: .thirtyMinutes, location: "Din Tai Fung")
        XCTAssertEqual(Reminders.body(e, location: e.location), "12:00 - 13:30 · Din Tai Fung")
        XCTAssertEqual(Reminders.body(e, location: ""), "12:00 - 13:30")
    }
}
