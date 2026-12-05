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

    private func draft(_ title: String, tags: [UUID] = []) -> EventDraft {
        let start = Date(timeIntervalSince1970: 1_800_000_000)
        var d = EventDraft(start: start, end: start.addingTimeInterval(3600), reminder: .thirtyMinutes)
        d.title = title
        d.tagIds = tags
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

    func testNormalizedDraft() {
        var d = draft("x")
        d.end = d.start.addingTimeInterval(-600)
        XCTAssertEqual(d.normalized().end, d.start)

        var allDay = draft("y")
        allDay.allDay = true
        allDay.end = allDay.start
        let n = allDay.normalized()
        XCTAssertEqual(n.start, DateLogic.startOfDay(allDay.start))
        XCTAssertEqual(n.end, n.start)
        XCTAssertFalse(draft("   ").canSave)
    }

    func testTagOrderIsKept() throws {
        let a = TagService.create(TagDraft(name: "A", colourHex: "#3a6fe8", icon: "star"), in: context)
        let b = TagService.create(TagDraft(name: "B", colourHex: "#2f9fe8", icon: "cup"), in: context)
        let event = EventService.create(draft("e", tags: [b.uid, a.uid]), in: context)
        let tags = try context.fetch(FetchDescriptor<Tag>(sortBy: [SortDescriptor(\.sortOrder)]))
        XCTAssertEqual(event.resolvedTags(in: tags).map(\.name), ["B", "A"])
    }

    func testDeletingTagKeepsEvents() throws {
        let a = TagService.create(TagDraft(name: "A", colourHex: "#3a6fe8", icon: "star"), in: context)
        let b = TagService.create(TagDraft(name: "B", colourHex: "#2f9fe8", icon: "cup"), in: context)
        _ = EventService.create(draft("one", tags: [a.uid, b.uid]), in: context)
        _ = EventService.create(draft("two", tags: [a.uid]), in: context)
        TagService.delete(a, in: context)

        let events = try allEvents()
        XCTAssertEqual(events.count, 2)
        XCTAssertEqual(events.first { $0.title == "one" }?.tagIds, [b.uid])
        XCTAssertEqual(events.first { $0.title == "two" }?.tagIds, [])
        XCTAssertEqual(try context.fetch(FetchDescriptor<Tag>()).count, 1)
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
