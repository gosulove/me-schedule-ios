import XCTest
import SwiftData
@testable import MyPlan

final class ServiceTests: XCTestCase {
    private var container: ModelContainer!
    private var context: ModelContext!

    override func setUpWithError() throws {
        container = try ModelContainer(
            for: Tag.self, Event.self,
            configurations: ModelConfiguration(isStoredInMemoryOnly: true)
        )
        context = ModelContext(container)
    }

    private func draft(_ title: String, tag: UUID? = nil) -> EventDraft {
        var d = EventDraft(start: Date(timeIntervalSince1970: 1_800_000_000))
        d.title = title
        d.tagId = tag
        return d
    }

    private func allEvents() throws -> [Event] { try context.fetch(FetchDescriptor<Event>()) }

    func testCreateUpdateDeleteEvent() throws {
        let event = EventService.create(draft("  Team Sync  "), in: context)
        XCTAssertEqual(try allEvents().count, 1)
        XCTAssertEqual(event.title, "Team Sync")

        var changed = draft("Team Sync 2")
        changed.location = "Room 1"
        changed.reminder = .oneHour
        EventService.update(event, with: changed, in: context)
        let stored = try XCTUnwrap(try allEvents().first)
        XCTAssertEqual(stored.title, "Team Sync 2")
        XCTAssertEqual(stored.location, "Room 1")
        XCTAssertEqual(stored.reminder, .oneHour)

        EventService.delete(stored, in: context)
        XCTAssertTrue(try allEvents().isEmpty)
    }

    func testNewEventDefaults() {
        let d = EventDraft.new(on: Date(timeIntervalSince1970: 1_800_000_000), now: Date(timeIntervalSince1970: 1_800_000_000))
        XCTAssertEqual(d.reminder, .oneHour)
        XCTAssertEqual(d.repeatCount, 1)
        XCTAssertNil(d.tagId)
        XCTAssertFalse(draft("   ").canSave)
    }

    func testRepeatCountSavedAndClamped() throws {
        var d = draft("r")
        d.repeatCount = 4
        let e = EventService.create(d, in: context)
        XCTAssertEqual(e.repeatCount, 4)
        d.repeatCount = 99
        EventService.update(e, with: d, in: context)
        XCTAssertEqual(e.repeatCount, 9)
    }

    func testSingleTagReplaceAndClear() throws {
        let a = TagService.create(TagDraft(name: "A", colourHex: "#3a6fe8", icon: "star"), in: context)
        let b = TagService.create(TagDraft(name: "B", colourHex: "#2f9fe8", icon: "cup"), in: context)
        let event = EventService.create(draft("e", tag: a.uid), in: context)
        let tags = try context.fetch(FetchDescriptor<Tag>(sortBy: [SortDescriptor(\.sortOrder)]))
        XCTAssertEqual(event.resolvedTags(in: tags).map(\.name), ["A"])
        EventService.update(event, with: draft("e", tag: b.uid), in: context)
        XCTAssertEqual(event.tagIds, [b.uid])
        EventService.update(event, with: draft("e", tag: nil), in: context)
        XCTAssertEqual(event.tagIds, [])
    }

    func testDeletingTagKeepsEvents() throws {
        let a = TagService.create(TagDraft(name: "A", colourHex: "#3a6fe8", icon: "star"), in: context)
        let b = TagService.create(TagDraft(name: "B", colourHex: "#2f9fe8", icon: "cup"), in: context)
        _ = EventService.create(draft("one", tag: a.uid), in: context)
        _ = EventService.create(draft("two", tag: b.uid), in: context)
        TagService.delete(a, in: context)

        let events = try allEvents()
        XCTAssertEqual(events.count, 2)
        XCTAssertEqual(events.first { $0.title == "one" }?.tagIds, [])
        XCTAssertEqual(events.first { $0.title == "two" }?.tagIds, [b.uid])
        XCTAssertEqual(try context.fetch(FetchDescriptor<Tag>()).count, 1)
    }

    // MARK: Upgrade from 2.0

    private var cal: Calendar { DateLogic.calendar }

    /// An event as 2.0 stored it.
    private func legacy(_ title: String, start: Date, end: Date, allDay: Bool, tags: [UUID], reminder: ReminderOption) -> Event {
        let e = Event(title: title, start: start, reminder: reminder, location: "Room", notes: "memo")
        e.end = end
        e.allDay = allDay
        e.tagIds = tags
        context.insert(e)
        return e
    }

    func testUpgradeFrom20KeepsEverythingAndAppliesRules() throws {
        let t1 = UUID(), t2 = UUID()
        let day = cal.date(from: DateComponents(year: 2026, month: 12, day: 9))!
        let timedStart = cal.date(from: DateComponents(year: 2026, month: 12, day: 4, hour: 12))!
        let allDay = legacy("Trip", start: day, end: day.addingTimeInterval(2 * 86_400), allDay: true,
                            tags: [t1, t2], reminder: .thirtyMinutes)
        let timed = legacy("Lunch", start: timedStart, end: timedStart.addingTimeInterval(5400), allDay: false,
                           tags: [t2], reminder: .none)
        let multi = legacy("Dinner", start: timedStart, end: timedStart.addingTimeInterval(3600), allDay: false,
                           tags: [t2, t1], reminder: .tenMinutes)
        try context.save()

        Migration.run(context)
        _ = allDay; _ = timed; _ = multi
        let events = try allEvents()
        XCTAssertEqual(events.count, 3)   // nothing lost

        let a = try XCTUnwrap(events.first { $0.title == "Trip" })
        XCTAssertFalse(a.allDay)
        let h = DateLogic.calendar.dateComponents([.hour, .minute], from: a.start)
        XCTAssertEqual(h.hour, 9)
        XCTAssertEqual(h.minute, 0)
        XCTAssertTrue(DateLogic.calendar.isDate(a.start, inSameDayAs: day))
        XCTAssertEqual(a.tagIds, [t1])                   // only the first tag
        XCTAssertEqual(a.reminder, .thirtyMinutes)       // reminder kept
        XCTAssertEqual(a.repeatCount, 1)
        XCTAssertEqual(a.end, a.start)

        let l = try XCTUnwrap(events.first { $0.title == "Lunch" })
        XCTAssertEqual(l.start, timedStart)              // timed event keeps its start
        XCTAssertEqual(l.reminder, .none)
        XCTAssertEqual(l.tagIds, [t2])
        XCTAssertEqual(l.location, "Room")
        XCTAssertEqual(l.notes, "memo")

        let m = try XCTUnwrap(events.first { $0.title == "Dinner" })
        XCTAssertEqual(m.tagIds, [t2])
        XCTAssertEqual(m.reminder, .tenMinutes)
    }

    func testUpgradeIsIdempotent() throws {
        let day = cal.date(from: DateComponents(year: 2026, month: 12, day: 9))!
        let e = legacy("Trip", start: day, end: day, allDay: true, tags: [UUID(), UUID()], reminder: .oneHour)
        XCTAssertTrue(Migration.upgradeFrom20(e))
        let start = e.start, tags = e.tagIds
        XCTAssertFalse(Migration.upgradeFrom20(e))
        XCTAssertEqual(e.start, start)
        XCTAssertEqual(e.tagIds, tags)
    }

    func testUpgradedAllDayEventRemindsFromNineAm() throws {
        let day = DateLogic.calendar.date(from: DateComponents(year: 2026, month: 12, day: 9))!
        let e = legacy("Trip", start: day, end: day, allDay: true, tags: [], reminder: .oneHour)
        Migration.upgradeFrom20(e)
        let fire = Reminders.fireDates(start: e.start, reminder: e.reminder, repeatCount: e.repeatCount)
        let c = DateLogic.calendar.dateComponents([.hour, .minute], from: fire[0])
        XCTAssertEqual(c.hour, 8)    // 1 hour before 09:00
        XCTAssertEqual(c.minute, 0)
    }

    // MARK: 2.1.2: optional date and time

    func testStoreOpensWithEventsFromBefore() throws {
        // A 2.1.1 event has no hasDate / hasTime / createdAt of its own: it must read as a timed event.
        let start = Date(timeIntervalSince1970: 1_800_000_000)
        let e = legacy("Old", start: start, end: start, allDay: false, tags: [], reminder: .oneHour)
        try context.save()
        Migration.run(context)
        let stored = try XCTUnwrap(try allEvents().first)
        XCTAssertTrue(stored.hasDate)
        XCTAssertTrue(stored.hasTime)
        XCTAssertNil(stored.doneAt)
        XCTAssertEqual(stored.start, start)
        XCTAssertEqual(stored.reminder, .oneHour)
        XCTAssertTrue(e.isTimed)
    }

    func testUpgradeTurnsDateOnlyEventsIntoNoDate() throws {
        let day = Date(timeIntervalSince1970: 1_800_000_000)
        let dateOnly = legacy("Gift", start: day, end: day, allDay: false, tags: [], reminder: .thirtyMinutes)
        dateOnly.hasTime = false     // 2.1.2 "date only"
        let odd = legacy("Odd", start: day, end: day, allDay: false, tags: [], reminder: .oneHour)
        odd.hasDate = false          // no date but flagged as having a time
        let noDate = legacy("Passport", start: Event.noDateStart, end: Event.noDateStart, allDay: false, tags: [], reminder: .none)
        noDate.hasDate = false
        noDate.hasTime = false
        let timed = legacy("Lunch", start: day, end: day, allDay: false, tags: [], reminder: .oneHour)
        try context.save()
        Migration.run(context)
        for e in [dateOnly, odd, noDate] {
            XCTAssertFalse(e.hasDate)
            XCTAssertFalse(e.hasTime)
            XCTAssertEqual(e.start, Event.noDateStart)
            XCTAssertEqual(e.reminder, .none)
            XCTAssertNil(e.doneAt)
        }
        XCTAssertTrue(timed.hasDate)
        XCTAssertEqual(timed.start, day)
        XCTAssertEqual(timed.reminder, .oneHour)
        XCTAssertNil(timed.doneAt)
        XCTAssertEqual(try allEvents().count, 4)      // nothing lost
        XCTAssertFalse(Migration.upgradeFrom20(dateOnly))   // idempotent
    }

    func testSavingNoDateEvents() throws {
        var d = draft("Renew Passport")
        d.reminder = .thirtyMinutes
        d.repeatCount = 3
        d.hasDate = false
        let noDate = EventService.create(d, in: context)
        XCTAssertFalse(noDate.hasDate)
        XCTAssertEqual(noDate.start, Event.noDateStart)
        XCTAssertEqual(noDate.reminder, .none)
        XCTAssertEqual(noDate.repeatCount, 1)

        // Giving it a date later makes it a timed event; the chosen reminder is kept.
        var t = EventDraft(noDate)
        XCTAssertFalse(t.hasDate)
        XCTAssertEqual(t.reminder, .oneHour)      // defaults offered again
        t.hasDate = true
        t.start = Date(timeIntervalSince1970: 1_800_000_000)
        t.reminder = .tenMinutes
        t.repeatCount = 2
        EventService.update(noDate, with: t, in: context)
        XCTAssertTrue(noDate.isTimed)
        XCTAssertEqual(noDate.reminder, .tenMinutes)
        XCTAssertEqual(noDate.repeatCount, 2)
    }

    // MARK: Done and Undo (2.2)

    private let now = Date(timeIntervalSince1970: 1_800_000_000)

    func testDoneMovesToPastAndKeepsFutureStart() throws {
        let future = now.addingTimeInterval(86_400)
        var d = draft("Lunch")
        d.start = future
        let e = EventService.create(d, in: context)
        XCTAssertTrue(DateLogic.isUpcoming(e, now: now))
        DoneService.markDone(e, now: now, in: context)
        XCTAssertEqual(e.doneAt, now)
        XCTAssertFalse(DateLogic.isUpcoming(e, now: now))
        XCTAssertTrue(DateLogic.isPast(e, now: now))
        XCTAssertEqual(e.start, future)
        // Reminders are cancelled.
        XCTAssertTrue(Reminders.plan([ReminderInput(e)], now: now).isEmpty)
    }

    func testUndoBeforeStartBringsEventAndRemindersBack() throws {
        var d = draft("Lunch")
        d.start = now.addingTimeInterval(86_400)
        d.reminder = .thirtyMinutes
        let e = EventService.create(d, in: context)
        DoneService.markDone(e, now: now, in: context)
        DoneService.undo(e, now: now.addingTimeInterval(60), in: context)
        XCTAssertNil(e.doneAt)
        XCTAssertTrue(e.hasDate)
        XCTAssertEqual(e.start, d.start)
        XCTAssertTrue(DateLogic.isUpcoming(e, now: now))
        XCTAssertEqual(Reminders.plan([ReminderInput(e)], now: now).count, 1)
    }

    func testUndoAfterStartBecomesNoDate() throws {
        var d = draft("Old")
        d.start = now.addingTimeInterval(-7200)       // already elapsed
        let elapsed = EventService.create(d, in: context)
        DoneService.undo(elapsed, now: now, in: context)   // elapsed, never done
        XCTAssertFalse(elapsed.hasDate)
        XCTAssertEqual(elapsed.start, Event.noDateStart)
        XCTAssertEqual(elapsed.reminder, .none)
        XCTAssertTrue(DateLogic.partition([elapsed], now: now).anytime.count == 1)

        var f = draft("Done late")
        f.start = now.addingTimeInterval(3600)
        let done = EventService.create(f, in: context)
        DoneService.markDone(done, now: now, in: context)
        // Time passes beyond the start, then Undo: No date, not done.
        DoneService.undo(done, now: now.addingTimeInterval(7200), in: context)
        XCTAssertNil(done.doneAt)
        XCTAssertFalse(done.hasDate)
        XCTAssertEqual(DateLogic.partition([done], now: now.addingTimeInterval(7200)).anytime.count, 1)
        XCTAssertEqual(try allEvents().count, 2)       // nothing deleted
    }

    func testUrgentDoneThenUndoKeepsUrgentAndStart() throws {
        var d = draft("Pay Bill")
        d.start = now.addingTimeInterval(-7200)       // start time already passed
        d.urgent = true
        let e = EventService.create(d, in: context)
        XCTAssertTrue(e.urgent)
        XCTAssertEqual(DateLogic.partition([e], now: now).urgent.count, 1)   // not in Past by itself
        DoneService.markDone(e, now: now, in: context)
        XCTAssertEqual(DateLogic.partition([e], now: now).past.count, 1)
        // Undo: still Urgent, same start time, back in the pinned card.
        DoneService.undo(e, now: now.addingTimeInterval(60), in: context)
        XCTAssertNil(e.doneAt)
        XCTAssertTrue(e.urgent)
        XCTAssertTrue(e.hasDate)
        XCTAssertEqual(e.start, d.start)
        XCTAssertEqual(DateLogic.partition([e], now: now).urgent.count, 1)
        // Existing events are not urgent by default.
        XCTAssertFalse(EventService.create(draft("Plain"), in: context).urgent)
    }

    func testDoneAndUndoOfNoDateEvent() throws {
        var d = draft("Passport")
        d.hasDate = false
        let e = EventService.create(d, in: context)
        XCTAssertEqual(DateLogic.partition([e], now: now).anytime.count, 1)
        DoneService.markDone(e, now: now, in: context)
        XCTAssertEqual(DateLogic.partition([e], now: now).past.count, 1)
        DoneService.undo(e, now: now, in: context)
        XCTAssertNil(e.doneAt)
        XCTAssertFalse(e.hasDate)
        XCTAssertEqual(DateLogic.partition([e], now: now).anytime.count, 1)
    }

    func testEditingKeepsDoneState() throws {
        var d = draft("Lunch")
        d.start = now.addingTimeInterval(86_400)
        let e = EventService.create(d, in: context)
        DoneService.markDone(e, now: now, in: context)
        d.title = "Lunch 2"
        EventService.update(e, with: d, in: context)
        XCTAssertEqual(e.doneAt, now)
    }

    func testTagNamesMustBeUnique() throws {
        let a = TagService.create(TagDraft(name: "Work", colourHex: "#3a6fe8", icon: "star"), in: context)
        let tags = try context.fetch(FetchDescriptor<Tag>())
        XCTAssertFalse(TagService.nameIsAvailable(" work ", excluding: nil, in: tags))
        XCTAssertTrue(TagService.nameIsAvailable("Work", excluding: a, in: tags))
        XCTAssertTrue(TagService.nameIsAvailable("Play", excluding: nil, in: tags))
        XCTAssertFalse(TagService.nameIsAvailable("  ", excluding: nil, in: tags))
    }
}
