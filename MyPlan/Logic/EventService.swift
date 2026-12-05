import Foundation
import SwiftData

/// Editable copy of an event, used by the form.
struct EventDraft: Equatable {
    var title: String = ""
    var start: Date
    var end: Date
    var allDay: Bool = false
    var reminder: ReminderOption
    var tagIds: [UUID] = []
    var location: String = ""
    var notes: String = ""

    init(start: Date, end: Date, reminder: ReminderOption) {
        self.start = start
        self.end = end
        self.reminder = reminder
    }

    init(_ e: Event) {
        title = e.title
        start = e.start
        end = e.end
        allDay = e.allDay
        reminder = e.reminder
        tagIds = e.tagIds
        location = e.location
        notes = e.notes
    }

    var canSave: Bool { !title.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty }

    /// New event on `day`: next whole hour, one hour long.
    static func new(on day: Date, now: Date, reminder: ReminderOption,
                    calendar cal: Calendar = DateLogic.calendar) -> EventDraft {
        let start = DateLogic.newEventStart(on: day, now: now, calendar: cal)
        return EventDraft(start: start, end: start.addingTimeInterval(3600), reminder: reminder)
    }

    /// Trimmed text, all-day dates snapped to midnight, end never before start.
    func normalized(calendar cal: Calendar = DateLogic.calendar) -> EventDraft {
        var d = self
        d.title = title.trimmingCharacters(in: .whitespacesAndNewlines)
        d.location = location.trimmingCharacters(in: .whitespacesAndNewlines)
        d.notes = notes.trimmingCharacters(in: .whitespacesAndNewlines)
        if allDay {
            d.start = cal.startOfDay(for: start)
            d.end = max(cal.startOfDay(for: end), d.start)
        } else if end < start {
            d.end = start
        }
        return d
    }
}

enum EventService {
    @discardableResult
    static func create(_ draft: EventDraft, in context: ModelContext) -> Event {
        let d = draft.normalized()
        let event = Event(title: d.title, start: d.start, end: d.end, allDay: d.allDay,
                          reminder: d.reminder, tagIds: d.tagIds, location: d.location, notes: d.notes)
        context.insert(event)
        try? context.save()
        return event
    }

    static func update(_ event: Event, with draft: EventDraft, in context: ModelContext) {
        let d = draft.normalized()
        event.title = d.title
        event.start = d.start
        event.end = d.end
        event.allDay = d.allDay
        event.reminder = d.reminder
        event.tagIds = d.tagIds
        event.location = d.location
        event.notes = d.notes
        try? context.save()
    }

    static func delete(_ event: Event, in context: ModelContext) {
        context.delete(event)
        try? context.save()
    }
}

struct TagDraft: Equatable {
    var name: String
    var colourHex: String
    var icon: String
}

enum TagService {
    /// Names must be unique (ignoring case and surrounding spaces).
    static func nameIsAvailable(_ name: String, excluding tag: Tag?, in tags: [Tag]) -> Bool {
        let n = name.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        return !n.isEmpty && !tags.contains { $0 !== tag && $0.name.lowercased() == n }
    }

    @discardableResult
    static func create(_ draft: TagDraft, in context: ModelContext) -> Tag {
        let existing = (try? context.fetch(FetchDescriptor<Tag>())) ?? []
        let order = (existing.map(\.sortOrder).max() ?? -1) + 1
        let tag = Tag(name: draft.name.trimmingCharacters(in: .whitespacesAndNewlines),
                      colourHex: draft.colourHex, icon: draft.icon, sortOrder: order)
        context.insert(tag)
        try? context.save()
        return tag
    }

    static func update(_ tag: Tag, with draft: TagDraft, in context: ModelContext) {
        tag.name = draft.name.trimmingCharacters(in: .whitespacesAndNewlines)
        tag.colourHex = draft.colourHex
        tag.icon = draft.icon
        try? context.save()
    }

    /// Deletes only the tag; events using it are kept and simply lose that tag.
    static func delete(_ tag: Tag, in context: ModelContext) {
        let id = tag.uid
        let events = (try? context.fetch(FetchDescriptor<Event>())) ?? []
        for e in events where e.tagIds.contains(id) { e.tagIds.removeAll { $0 == id } }
        context.delete(tag)
        try? context.save()
    }
}
