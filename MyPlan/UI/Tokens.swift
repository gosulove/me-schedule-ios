import SwiftUI

// Design tokens. Source: me-schedule-spec (design/tokens.json), design/tokens.json.
// Keep values identical to the spec; change them only when the spec changes.

extension SwiftUI.Color {
    init(hex: UInt32, alpha: Double = 1) {
        self.init(
            .sRGB,
            red: Double((hex >> 16) & 0xFF) / 255,
            green: Double((hex >> 8) & 0xFF) / 255,
            blue: Double(hex & 0xFF) / 255,
            opacity: alpha
        )
    }
}

enum Tokens {
    static let canvas = CGSize(width: 390, height: 844)

    enum Color {
        static let background = SwiftUI.Color(hex: 0xF1F0F6)
        static let surface = SwiftUI.Color(hex: 0xFFFFFF)
        static let textPrimary = SwiftUI.Color(hex: 0x0B0B0D)
        static let textSecondary = SwiftUI.Color(hex: 0x55555C)
        static let fieldFill = SwiftUI.Color(hex: 0xE9E9ED)
        static let divider = SwiftUI.Color(hex: 0xE3E3E8)
        static let outline = SwiftUI.Color(hex: 0x9A9AA2)
        static let link = SwiftUI.Color(hex: 0x0A58CA)
        static let destructive = SwiftUI.Color(hex: 0xC0121F)
        static let switchOn = SwiftUI.Color(hex: 0x34C759)
        static let eventDot = SwiftUI.Color(hex: 0xF4525A)
        static let ringStart = SwiftUI.Color(hex: 0xF4525A)
        static let ringEnd = SwiftUI.Color(hex: 0xF5AD6A)
        static let ringTrack = SwiftUI.Color(hex: 0xE8E8EC)
        /// 2.4: Urgent red (tokens.json urgent).
        static let urgent = SwiftUI.Color(hex: 0xE5322D)
        static let urgentShadow = SwiftUI.Color(.sRGB, red: 229 / 255, green: 50 / 255, blue: 45 / 255, opacity: 0.35)
        static let switchOff = SwiftUI.Color(hex: 0xD6D6DC)
    }

    /// The 16 selectable tag colours, in spec order (tokens.json tagPalette).
    static let tagPalette: [UInt32] = [
        0x3A6FE8, 0x2F9FE8, 0x1AA7B8, 0x1C9C8F,
        0x2E9E5B, 0x7CB342, 0xEE9A22, 0xF2C200,
        0xEE6638, 0xE5483F, 0xE0457B, 0xC2409F,
        0x8A5FE0, 0x5B5BD6, 0x795548, 0x607D8B,
    ]

    /// Gradient (start, end) keyed by tag colour hex (tokens.json tagGradient). Independent of tag name.
    static let tagGradient: [UInt32: (start: UInt32, end: UInt32)] = [
        0x3A6FE8: (0x4AA8F2, 0x4A68E6),
        0x2F9FE8: (0x35C6DC, 0x2F8FE0),
        0x1AA7B8: (0x3CC3D0, 0x1B8FB0),
        0x1C9C8F: (0x3FAE72, 0x1C8F92),
        0x2E9E5B: (0x58BD5C, 0x27864A),
        0x7CB342: (0x9CCC5A, 0x5F9A2E),
        0xEE9A22: (0xF5AC2C, 0xDD7D12),
        0xF2C200: (0xF7D24A, 0xE8A800),
        0xEE6638: (0xF59A2E, 0xEE6F45),
        0xE5483F: (0xF26B5E, 0xD23232),
        0xE0457B: (0xF2709C, 0xD63A78),
        0xC2409F: (0xDC6CC0, 0xA8318C),
        0x8A5FE0: (0xB273EE, 0x7C5EE0),
        0x5B5BD6: (0x7F86EA, 0x4B4BC4),
        0x795548: (0x9A7260, 0x5D4037),
        0x607D8B: (0x8AA4B2, 0x4E6672),
    ]

    enum LargeIcon {
        static let backdropAlpha = 0.15
        static let noTagTint = SwiftUI.Color(hex: 0x8E8E93)
        static let noTagBackdrop = SwiftUI.Color(hex: 0xE9E9ED)
    }

    struct TagDefault { let name: String; let colour: UInt32; let icon: String }
    static let tagDefaults: [TagDefault] = [
        TagDefault(name: "Work", colour: 0x3A6FE8, icon: "briefcase"),
        TagDefault(name: "Dining", colour: 0x2F9FE8, icon: "fork-knife"),
        TagDefault(name: "Travel", colour: 0x8A5FE0, icon: "plane"),
        TagDefault(name: "Important", colour: 0xEE6638, icon: "star"),
    ]
    /// The 40 selectable tag icons, in spec order (tokens.json tagIconChoices); the first 10 are the old ones.
    static let tagIconChoices: [String] = [
        "briefcase", "fork-knife", "plane", "cup", "star",
        "heart", "house", "book", "car", "plus-cross",
        "cake-candles", "cart-shopping", "dumbbell", "graduation-cap", "music",
        "gift", "paw", "pills", "phone", "money-bill",
        "bed", "umbrella-beach", "bus", "film", "camera",
        "wrench", "shirt", "tooth", "baby", "people-group",
        "laptop", "gamepad", "bolt", "sun", "fire",
        "leaf", "file-invoice", "hospital", "scissors", "suitcase",
    ]

    enum Font {
        static let screenTitle = SwiftUI.Font.system(size: 36, weight: .bold)
        static let settingsTitle = SwiftUI.Font.system(size: 34, weight: .bold)
        static let monthTitle = SwiftUI.Font.system(size: 28, weight: .bold)
        static let cardTitleLarge = SwiftUI.Font.system(size: 24, weight: .heavy)
        static let heroTitle = SwiftUI.Font.system(size: 22, weight: .heavy)
        static let cardTitle = SwiftUI.Font.system(size: 19, weight: .heavy)
        static let body = SwiftUI.Font.system(size: 17, weight: .regular)
        static let secondary = SwiftUI.Font.system(size: 14, weight: .regular)
        static let caption = SwiftUI.Font.system(size: 13, weight: .regular)
    }

    enum Radius {
        static let card: CGFloat = 24
        static let sheet: CGFloat = 22
        static let tagButton: CGFloat = 16
        static let field: CGFloat = 11
        static let weekDay: CGFloat = 18
        static let monthDay: CGFloat = 16
    }
    enum Spacing {
        static let pageMargin: CGFloat = 20
        static let cardGapHome: CGFloat = 14
        static let cardGapForm: CGFloat = 10
    }

    enum Shadow {
        static let cardColor = SwiftUI.Color(.sRGB, red: 40 / 255, green: 35 / 255, blue: 70 / 255, opacity: 0.10)
        static let cardX: CGFloat = 0
        static let cardY: CGFloat = 8
        static let cardBlur: CGFloat = 20
    }
}

/// Icon assets imported from design/icons (template images, tinted at runtime).
enum AppIcon: String, CaseIterable {
    case bell = "bell"
    case book = "book"
    case briefcase = "briefcase"
    case calendar = "calendar"
    case car = "car"
    case chevronLeft = "chevron-left"
    case chevronRight = "chevron-right"
    case clock = "clock"
    case cup = "cup"
    case forkKnife = "fork-knife"
    case heart = "heart"
    case homeOutline = "home-outline"
    case hourglass = "hourglass"
    case house = "house"
    case medical = "medical"
    case more = "more"
    case note = "note"
    case pin = "pin"
    case plane = "plane"
    case plusCross = "plus-cross"
    case plus = "plus"
    case `repeat` = "repeat"
    case sliders = "sliders"
    case star = "star"

    var image: Image { Image("icon-\(rawValue)") }
}
