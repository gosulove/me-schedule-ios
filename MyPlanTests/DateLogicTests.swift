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
        XCTAssertEqual(DateLogic.weekDays(containing: d(2026, 12, 4), calendar: cal).count, 7)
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

    func testRingLive() {
        let sync = Slot(start: d(2026, 12, 4, 9), end: d(2026, 12, 4, 10, 12))
        let lunch = Slot(start: d(2026, 12, 4, 12), end: d(2026, 12, 4, 13, 30))
        let info = DateLogic.ringInfo(events: [lunch, sync], now: d(2026, 12, 4, 9, 42))
        XCTAssertEqual(info?.kind, .live)
        XCTAssertEqual(info?.minutes, 30)
        XCTAssertEqual(info?.progress ?? 0, 42.0 / 72.0, accuracy: 0.001)
    }

    func testRingNextAndNone() {
        let lunch = Slot(start: d(2026, 12, 4, 12), end: d(2026, 12, 4, 13, 30))
        let info = DateLogic.ringInfo(events: [lunch], now: d(2026, 12, 4, 11, 42))
        XCTAssertEqual(info?.kind, .next)
        XCTAssertEqual(info?.minutes, 18)
        XCTAssertNil(DateLogic.ringInfo(events: [lunch], now: d(2026, 12, 4, 14)))
        let allDay = Slot(start: d(2026, 12, 4), end: d(2026, 12, 4), allDay: true)
        XCTAssertNil(DateLogic.ringInfo(events: [allDay], now: d(2026, 12, 4, 9)))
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
