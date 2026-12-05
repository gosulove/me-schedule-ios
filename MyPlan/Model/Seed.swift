import Foundation
import SwiftData

enum Seed {
    private static let flagKey = "defaultTagsSeeded"

    static func hexString(_ value: UInt32) -> String { String(format: "#%06x", value) }

    /// First launch only: insert the default tags. Deleted defaults are not brought back.
    static func ensureDefaultTags(_ context: ModelContext) {
        guard !UserDefaults.standard.bool(forKey: flagKey) else { return }
        let existing = (try? context.fetchCount(FetchDescriptor<Tag>())) ?? 0
        if existing == 0 {
            for (index, d) in Tokens.tagDefaults.enumerated() {
                context.insert(Tag(name: d.name, colourHex: hexString(d.colour), icon: d.icon, sortOrder: index))
            }
            try? context.save()
        }
        UserDefaults.standard.set(true, forKey: flagKey)
    }
}
