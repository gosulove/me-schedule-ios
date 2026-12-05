import Foundation
import SwiftData

/// Editable copy of an event, used by the form.
struct EventDraft: Equatable {
    var title: String = ""
    var start: Date
    var reminder: ReminderOption
    var repeatCount: Int = 1
    var tagId: UUID?
    var location: String = ""
    var notes: String = ""

    init(start: Date, reminder: ReminderOption = .oneHour) {
        self.start = start
        self.reminder = reminder
    }

    init(_ e: Event) {
        title = e.title
        start = e.start
        reminder = e.reminder
        repeatCount = min(max(e.repeatCount, 1), Reminders.maxRepeat)
        tagId = e.tagId
        location = e.location
        notes = e.notes
    }

    var canSave: Bool { !title.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty }

    /// New event on `day`: next whole hour, 1 hour before, once, no tag.
    static func new(on day: Date, now: Date, calendar cal: Calendar = DateLogic.calendar) -> EventDraft {
        EventDraft(start: DateLogic.newEventStart(on: day, now: now, calendar: cal))
    }

    /// Trimmed text and a valid repeat count.
    func normalized() -> EventDraft {
        var d = self
        d.title = title.trimmingCharacters(in: .whitespacesAndNewlines)
        d.location = location.trimmingCharacters(in: .whitespacesAndNewlines)
        d.notes = notes.trimmingCharacters(in: .whitespacesAndNewlines)
        d.repeatCount = min(max(repeatCount, 1), Reminders.maxRepeat)
        return d
    }
}

enum EventService {
    @discardableResult
    static func create(_ draft: EventDraft, in context: ModelContext) -> Event {
        let d = draft.normalized()
        let event = Event(title: d.title, start: d.start, reminder: d.reminder, repeatCount: d.repeatCount,
                          tagId: d.tagId, location: d.location, notes: d.notes)
        context.insert(event)
        try? context.save()
        return event
    }

    static func update(_ event: Event, with draft: EventDraft, in context: ModelContext) {
        let d = draft.normalized()
        event.title = d.title
        event.start = d.start
        event.end = d.start
        event.allDay = false
        event.reminder = d.reminder
        event.repeatCount = d.repeatCount
        event.tagId = d.tagId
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
