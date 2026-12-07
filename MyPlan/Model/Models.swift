import Foundation
import SwiftData

enum ReminderOption: String, CaseIterable, Codable {
    case tenMinutes = "10m"
    case thirtyMinutes = "30m"
    case oneHour = "1h"
    case none = "none"

    static let defaultOption: ReminderOption = .oneHour

    /// Seconds before the start; nil for `none`.
    var leadTime: TimeInterval? {
        switch self {
        case .tenMinutes: return 10 * 60
        case .thirtyMinutes: return 30 * 60
        case .oneHour: return 60 * 60
        case .none: return nil
        }
    }

    var label: String {
        switch self {
        case .tenMinutes: return "10 min before"
        case .thirtyMinutes: return "30 min before"
        case .oneHour: return "1 hour before"
        case .none: return "None"
        }
    }
}

@Model
final class Tag {
    @Attribute(.unique) var uid: UUID
    var name: String
    var colourHex: String
    var icon: String
    var sortOrder: Int

    init(name: String, colourHex: String, icon: String, sortOrder: Int) {
        self.uid = UUID()
        self.name = name
        self.colourHex = colourHex
        self.icon = icon
        self.sortOrder = sortOrder
    }
}

@Model
final class Event {
    @Attribute(.unique) var uid: UUID
    var title: String
    /// Start date and time. Without a time it is the start of the day; without a date it is
    /// `Event.noDateStart` (see `hasDate` / `hasTime`).
    var start: Date
    /// 2.1.2: false = "No date" (an Anytime event). New column; existing rows are timed events.
    var hasDate: Bool = true
    /// Always equals `hasDate` since 2.2 (there is no "No time" any more). Kept so the 2.1.x store opens unchanged.
    var hasTime: Bool = true
    /// 2.2: when Done was pressed; nil = not done. New optional column; existing rows are not done.
    var doneAt: Date?
    /// 2.4: pinned on Home until Done; never moves to Past by itself. New column; existing rows are not urgent.
    var urgent: Bool = false
    /// 2.1.2: creation time, used for the order of same-time and Anytime cards. Old rows keep the epoch.
    var createdAt: Date = Date(timeIntervalSince1970: 0)
    /// Legacy (2.0): the end time is no longer used. Kept only so existing stores open unchanged.
    var end: Date
    /// Legacy (2.0): all-day events are converted by `Migration.upgradeFrom20`; always false afterwards.
    var allDay: Bool
    var reminderRaw: String
    /// 2.1: how many times the reminder rings (1-9, 5 minutes apart). New column; existing rows get 1.
    var repeatCount: Int = 1
    /// 2.1: at most one tag (the first element). Stored as an array so the 2.0 store opens unchanged.
    var tagIds: [UUID]
    var location: String
    var notes: String

    var reminder: ReminderOption {
        get { ReminderOption(rawValue: reminderRaw) ?? .none }
        set { reminderRaw = newValue.rawValue }
    }

    /// The single tag of this event, if any.
    var tagId: UUID? {
        get { tagIds.first }
        set { tagIds = newValue.map { [$0] } ?? [] }
    }

    /// Stored `start` of an event without a date.
    static let noDateStart = Date(timeIntervalSince1970: 0)

    init(title: String, start: Date, hasDate: Bool = true,
         reminder: ReminderOption = .oneHour, repeatCount: Int = 1,
         tagId: UUID? = nil, location: String = "", notes: String = "", createdAt: Date = Date(),
         urgent: Bool = false) {
        self.uid = UUID()
        self.title = title
        let storedStart = hasDate ? start : Event.noDateStart
        self.start = storedStart
        self.hasDate = hasDate
        self.hasTime = hasDate
        self.createdAt = createdAt
        self.urgent = urgent
        self.end = storedStart
        self.allDay = false
        self.reminderRaw = reminder.rawValue
        self.repeatCount = repeatCount
        self.tagIds = tagId.map { [$0] } ?? []
        self.location = location
        self.notes = notes
    }
}

extension Event: Schedulable {}

extension Event {
    /// The event's tag as a 0-or-1 element array (ids of deleted tags are skipped).
    func resolvedTags(in all: [Tag]) -> [Tag] {
        tagId.flatMap { id in all.first { $0.uid == id } }.map { [$0] } ?? []
    }
}
