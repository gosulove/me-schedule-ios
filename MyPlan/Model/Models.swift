import Foundation
import SwiftData

enum ReminderOption: String, CaseIterable, Codable {
    case tenMinutes = "10m"
    case thirtyMinutes = "30m"
    case oneHour = "1h"
    case none = "none"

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
    var start: Date
    var end: Date
    var allDay: Bool
    var reminderRaw: String
    /// Tag ids in the order the user selected them.
    var tagIds: [UUID]
    var location: String
    var notes: String

    var reminder: ReminderOption {
        get { ReminderOption(rawValue: reminderRaw) ?? .none }
        set { reminderRaw = newValue.rawValue }
    }

    init(title: String, start: Date, end: Date, allDay: Bool = false,
         reminder: ReminderOption, tagIds: [UUID] = [], location: String = "", notes: String = "") {
        self.uid = UUID()
        self.title = title
        self.start = start
        self.end = end
        self.allDay = allDay
        self.reminderRaw = reminder.rawValue
        self.tagIds = tagIds
        self.location = location
        self.notes = notes
    }
}

extension Event: Schedulable {}

extension Event {
    /// Tags of this event in selection order; ids of deleted tags are skipped.
    func resolvedTags(in all: [Tag]) -> [Tag] {
        tagIds.compactMap { id in all.first { $0.uid == id } }
    }
}
