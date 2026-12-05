import XCTest
@testable import MyPlan

private struct Slot: Schedulable {
    var start: Date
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

    // MARK: Past rule (2.1): start + 1 hour

    func testUpcomingAndPastSplit() {
        let now = d(2026, 12, 4, 9, 42)
        let justPast = Slot(start: d(2026, 12, 4, 8, 42))      // exactly 1 hour ago -> past
        let live = Slot(start: d(2026, 12, 4, 8, 43))          // 59 min ago -> still upcoming (live)
        let later = Slot(start: d(2026, 12, 4, 12))
        let longAgo = Slot(start: d(2026, 12, 1, 10))
        let allDayLegacy = Slot(start: d(2026, 12, 3, 9))
        let parts = DateLogic.partition([later, longAgo, live, justPast, allDayLegacy], now: now)
        XCTAssertEqual(parts.upcoming.map(\.start), [live.start, later.start])
        // Latest start first.
        XCTAssertEqual(parts.past.map(\.start), [justPast.start, allDayLegacy.start, longAgo.start])
        XCTAssertTrue(DateLogic.isUpcoming(live, now: now))
        XCTAssertFalse(DateLogic.isUpcoming(justPast, now: now))
        XCTAssertTrue(DateLogic.isLive(live, now: now))
        XCTAssertFalse(DateLogic.isLive(later, now: now))
        // Starting right now is live; the moment it turns an hour old it is past.
        XCTAssertTrue(DateLogic.isLive(Slot(start: now), now: now))
        XCTAssertFalse(DateLogic.isUpcoming(Slot(start: now), now: now.addingTimeInterval(3600)))
    }

    func testHeroSelection() {
        let now = d(2026, 12, 4, 9, 42)
        let live1 = Slot(start: d(2026, 12, 4, 9))
        let live2 = Slot(start: d(2026, 12, 4, 9, 30))
        let later = Slot(start: d(2026, 12, 4, 12))
        let a = DateLogic.splitHero(upcoming: [live1, live2, later], now: now)
        XCTAssertEqual(a.hero?.start, live1.start)
        XCTAssertEqual(a.rest.map(\.start), [live2.start, later.start])
        let b = DateLogic.splitHero(upcoming: [later, Slot(start: d(2026, 12, 5, 9))], now: now)
        XCTAssertEqual(b.hero?.start, later.start)
        XCTAssertNil(DateLogic.splitHero(upcoming: [Slot](), now: now).hero)
    }

    func testRelativeText() {
        let now = d(2026, 12, 4, 9, 42)
        func rel(_ s: Slot) -> String { DateLogic.relativeText(s, now: now, calendar: cal) }
        XCTAssertEqual(rel(Slot(start: now)), "Just now")
        XCTAssertEqual(rel(Slot(start: now.addingTimeInterval(-59))), "Just now")
        XCTAssertEqual(rel(Slot(start: d(2026, 12, 4, 9))), "42 min ago")
        XCTAssertEqual(rel(Slot(start: d(2026, 12, 4, 8, 43))), "59 min ago")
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
        XCTAssertEqual(Fmt.ago(30), "30 min ago")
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
        // Everything passed, or no reminder: nothing scheduled.
        XCTAssertTrue(Reminders.plan([input(d(2026, 12, 4, 10), .thirtyMinutes)], now: now).isEmpty)
        XCTAssertTrue(Reminders.plan([input(d(2026, 12, 5, 10), .none, repeats: 4)], now: now).isEmpty)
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
