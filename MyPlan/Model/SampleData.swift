#if DEBUG
import Foundation
import SwiftData

/// Debug-only sample data (spec data/sample-data.json). Enabled by the launch argument
/// -UseSampleData; never compiled into Release builds.
enum SampleData {
    private static let parser: DateFormatter = {
        let f = DateFormatter()
        f.locale = Locale(identifier: "en_US_POSIX")
        f.dateFormat = "yyyy-MM-dd'T'HH:mm"
        return f
    }()

    private static func date(_ s: String) -> Date { parser.date(from: s) ?? Date() }

    /// 2026-12-04 09:42 in the device time zone.
    static let now = date("2026-12-04T09:42")

    private struct Row {
        let title, start: String
        let tags: [String]
        let location: String
        let notes: String
        let reminder: ReminderOption
        var hasDate = true
        var urgent = false
    }

    private static let rows: [Row] = [
        Row(title: "Pay IRAS Bill", start: "2026-12-04T09:00", tags: ["Work"], location: "Online", notes: "Due this week", reminder: .oneHour, urgent: true),
        Row(title: "Team Sync", start: "2026-12-04T09:00", tags: ["Work"], location: "Meeting Room 3A", notes: "", reminder: .thirtyMinutes),
        Row(title: "Lunch with Client", start: "2026-12-04T12:00", tags: ["Dining"], location: "Din Tai Fung, Taikoo Li", notes: "Table booked for two. Ask for the quiet corner near the window.", reminder: .thirtyMinutes),
        Row(title: "Dentist Visit", start: "2026-12-04T15:30", tags: ["Health"], location: "Orchard Road", notes: "Bring insurance card and last X-ray report", reminder: .thirtyMinutes),
        Row(title: "Family Dinner", start: "2026-12-04T19:30", tags: ["Family"], location: "Home", notes: "", reminder: .thirtyMinutes),
        Row(title: "Supplier Call", start: "2026-12-01T10:00", tags: ["Work"], location: "Online", notes: "", reminder: .thirtyMinutes),
        Row(title: "Flight to Beijing", start: "2026-12-09T15:30", tags: ["Travel"], location: "Terminal 3", notes: "Check in online one day before departure", reminder: .oneHour),
        Row(title: "Family Dinner", start: "2026-12-18T19:30", tags: ["Family"], location: "Home", notes: "", reminder: .thirtyMinutes),
        Row(title: "Renew Passport", start: "2026-12-04T00:00", tags: ["Work"], location: "", notes: "Check photo requirements", reminder: .none, hasDate: false),
        Row(title: "Buy Gift for Mum", start: "2026-12-11T00:00", tags: ["Family"], location: "", notes: "Something she can wear", reminder: .none, hasDate: false),
        Row(title: "Christmas Eve Dinner", start: "2026-12-24T19:00", tags: ["Family"], location: "Home", notes: "", reminder: .thirtyMinutes),
    ]

    /// `-ShowScreen same-time`: two more events at 12:00, next to Lunch with Client (design 13).
    static func addSameTimeEvents(to context: ModelContext) {
        let tags = (try? context.fetch(FetchDescriptor<Tag>())) ?? []
        func tag(_ name: String) -> UUID? { tags.first { $0.name == name }?.uid }
        context.insert(Event(title: "Supplier Call", start: date("2026-12-04T12:00"), reminder: .thirtyMinutes,
                             tagId: tag("Work"), location: "Online", notes: "Confirm December delivery",
                             createdAt: Date(timeIntervalSince1970: 2_000_000)))
        context.insert(Event(title: "Pick Up Parcel", start: date("2026-12-04T12:00"), reminder: .thirtyMinutes,
                             tagId: tag("Important"), location: "Orchard Road",
                             createdAt: Date(timeIntervalSince1970: 2_000_001)))
        try? context.save()
    }

    /// `-ShowScreen urgent-several` (design 17): two more Urgent events, one without a date.
    static func addUrgentEvents(to context: ModelContext) {
        context.insert(Event(title: "Call Plumber", start: Event.noDateStart, hasDate: false, reminder: .none,
                             createdAt: Date(timeIntervalSince1970: 4_000_000), urgent: true))
        context.insert(Event(title: "Submit Visa Form", start: date("2026-12-09T09:00"), reminder: .oneHour,
                             createdAt: Date(timeIntervalSince1970: 4_000_001), urgent: true))
        try? context.save()
    }

    /// `-ShowScreen new-urgent` (design 18): the New Event form filled in with an Urgent event.
    static func newUrgentDraft(in context: ModelContext) -> EventDraft {
        let tags = (try? context.fetch(FetchDescriptor<Tag>())) ?? []
        var d = EventDraft(start: date("2026-12-04T09:00"))
        d.title = "Pay IRAS Bill"
        d.tagId = tags.first { $0.name == "Work" }?.uid
        d.location = "Online"
        d.notes = "Due this week"
        d.urgent = true
        return d
    }

    /// `-ShowScreen month-busy`: seven events on the selected day, so the month list has to scroll.
    static func addBusyDay(to context: ModelContext) {
        let tags = (try? context.fetch(FetchDescriptor<Tag>())) ?? []
        func tag(_ name: String) -> UUID? { tags.first { $0.name == name }?.uid }
        let rows: [(String, String, String, String)] = [
            ("Gym Session", "2026-12-04T07:00", "Work", "Fitness Club"),
            ("Call with Bank", "2026-12-04T10:30", "Important", "Phone"),
            ("Groceries", "2026-12-04T17:45", "Family", "Market Place"),
        ]
        for (i, r) in rows.enumerated() {
            context.insert(Event(title: r.0, start: date(r.1), reminder: .none, tagId: tag(r.2), location: r.3,
                                 createdAt: Date(timeIntervalSince1970: 3_000_000 + Double(i))))
        }
        try? context.save()
    }

    static func load(into context: ModelContext) {
        var tags: [Tag] = []
        for (i, d) in Tokens.tagDefaults.enumerated() {
            tags.append(Tag(name: d.name, colourHex: Seed.hexString(d.colour), icon: d.icon, sortOrder: i))
        }
        tags.append(Tag(name: "Health", colourHex: "#8a5fe0", icon: "plus-cross", sortOrder: tags.count))
        tags.append(Tag(name: "Family", colourHex: "#1c9c8f", icon: "house", sortOrder: tags.count))
        tags.forEach { context.insert($0) }
        for (i, r) in rows.enumerated() {
            let id = r.tags.first.flatMap { name in tags.first { $0.name == name }?.uid }
            context.insert(Event(title: r.title, start: date(r.start), hasDate: r.hasDate,
                                 reminder: r.reminder, tagId: id, location: r.location, notes: r.notes,
                                 createdAt: Date(timeIntervalSince1970: 1_000_000 + Double(i)), urgent: r.urgent))
        }
        try? context.save()
    }
}
#endif
