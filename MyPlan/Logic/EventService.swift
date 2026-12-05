import Foundation
import SwiftData

/// Editable copy of an event, used by the form.
struct EventDraft: Equatable {
    var title: String = ""
    /// Date and time of the start. Without a time it is the start of the day; ignored without a date.
    var start: Date
    var hasDate: Bool = true
    var hasTime: Bool = true
    /// What the user chose. While the date or time is missing the form shows None and greys the rows,
    /// but these stay, so choosing a date and time again brings them back.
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
        hasDate = e.hasDate
        hasTime = e.hasDate && e.hasTime
        // An Anytime event stores no reminder; offer the defaults when it gets a date and time.
        reminder = (e.hasDate && e.hasTime) ? e.reminder : .oneHour
        repeatCount = (e.hasDate && e.hasTime) ? min(max(e.repeatCount, 1), Reminders.maxRepeat) : 1
        tagId = e.tagId
        location = e.location
        notes = e.notes
    }

    var canSave: Bool { !title.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty }

    /// Both date and time are set: reminders are possible.
    var isTimed: Bool { hasDate && hasTime }

    /// New event on `day`: next whole hour, 1 hour before, once, no tag.
    static func new(on day: Date, now: Date, calendar cal: Calendar = DateLogic.calendar) -> EventDraft {
        EventDraft(start: DateLogic.newEventStart(on: day, now: now, calendar: cal))
    }

    /// What gets stored: trimmed text, a valid repeat count, the start matching date / time,
    /// and no reminder for Anytime events.
    func normalized(calendar cal: Calendar = DateLogic.calendar) -> EventDraft {
        var d = self
        d.title = title.trimmingCharacters(in: .whitespacesAndNewlines)
        d.location = location.trimmingCharacters(in: .whitespacesAndNewlines)
        d.notes = notes.trimmingCharacters(in: .whitespacesAndNewlines)
        d.repeatCount = min(max(repeatCount, 1), Reminders.maxRepeat)
        if !hasDate {
            d.hasTime = false
            d.start = Event.noDateStart
        } else if !hasTime {
            d.start = cal.startOfDay(for: start)
        }
        if !d.isTimed {
            d.reminder = .none
            d.repeatCount = 1
        }
        return d
    }
}

enum EventService {
    @discardableResult
    static func create(_ draft: EventDraft, in context: ModelContext) -> Event {
        let d = draft.normalized()
        let event = Event(title: d.title, start: d.start, hasDate: d.hasDate, hasTime: d.hasTime,
                          reminder: d.reminder, repeatCount: d.repeatCount,
                          tagId: d.tagId, location: d.location, notes: d.notes)
        context.insert(event)
        try? context.save()
        return event
    }

    static func update(_ event: Event, with draft: EventDraft, in context: ModelContext) {
        let d = draft.normalized()
        event.title = d.title
        event.start = d.start
        event.hasDate = d.hasDate
        event.hasTime = d.hasTime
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
