import SwiftUI

extension SwiftUI.Color {
    init(hexString: String) {
        let s = hexString.trimmingCharacters(in: CharacterSet(charactersIn: "#"))
        self.init(hex: UInt32(s, radix: 16) ?? 0x8E8E93)
    }
}

extension Tokens {
    /// Values taken from design/html that tokens.json does not list.
    enum Aux {
        static let chipFill = SwiftUI.Color(hex: 0xECECF0)
        static let subtle = SwiftUI.Color(hex: 0x55555C)
        static let dimDay = SwiftUI.Color(hex: 0x6E6E76)
    }

    /// Gradient for a tag colour (keyed by colour, not by tag name).
    static func gradient(forColourHex hex: String) -> LinearGradient {
        let key = UInt32(hex.trimmingCharacters(in: CharacterSet(charactersIn: "#")), radix: 16)
        let pair = key.flatMap { tagGradient[$0] }
        let start = pair?.start ?? key ?? 0x8E8E93
        let end = pair?.end ?? start
        return LinearGradient(
            colors: [SwiftUI.Color(hex: start), SwiftUI.Color(hex: end)],
            startPoint: .topLeading, endPoint: .bottomTrailing
        )
    }

    /// Main card background when the event has no tag.
    static var noTagGradient: LinearGradient {
        LinearGradient(colors: [SwiftUI.Color(hex: 0x8E8E93), SwiftUI.Color(hex: 0x636366)],
                       startPoint: .topLeading, endPoint: .bottomTrailing)
    }

    static var liveGradient: LinearGradient {
        LinearGradient(
            colors: [SwiftUI.Color(hex: liveStatusGradient.start), SwiftUI.Color(hex: liveStatusGradient.end)],
            startPoint: .topLeading, endPoint: .bottomTrailing
        )
    }
}

extension View {
    /// White rounded card with the soft shadow. The shadow sits on the background only,
    /// so it does not blur the card's text and icons.
    func cardStyle(cornerRadius: CGFloat = Tokens.Radius.card) -> some View {
        background {
            RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                .fill(Tokens.Color.surface)
                .shadow(color: Tokens.Shadow.cardColor, radius: Tokens.Shadow.cardBlur / 2,
                        x: Tokens.Shadow.cardX, y: Tokens.Shadow.cardY)
        }
    }
}

struct IconImage: View {
    let name: String
    var size: CGFloat = 24
    var tint: Color = Tokens.Color.textPrimary

    var body: some View {
        Image("icon-\(name)")
            .renderingMode(.template)
            .resizable()
            .scaledToFit()
            .frame(width: size, height: size)
            .foregroundStyle(tint)
    }
}

struct TagPill: View {
    let title: String
    let gradient: LinearGradient
    var height: CGFloat = 28
    var fontSize: CGFloat = 14
    var hPadding: CGFloat = 14

    var body: some View {
        Text(title)
            .font(.system(size: fontSize, weight: .bold))
            .foregroundStyle(.white)
            .shadow(color: .black.opacity(0.35), radius: 1, x: 0, y: 1)
            .lineLimit(1)
            .padding(.horizontal, hPadding)
            .frame(height: height)
            .background(gradient, in: Capsule())
            .fixedSize(horizontal: true, vertical: false)
    }
}

struct CircleIconButton: View {
    let icon: String
    let label: String
    var size: CGFloat = 46
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            ZStack {
                Circle().stroke(Tokens.Color.outline, lineWidth: 2)
                IconImage(name: icon, size: 23)
            }
            .frame(width: size, height: size)
            .contentShape(Circle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(label)
    }
}

struct NoEventsCard: View {
    var title = "No events"
    var message = "Nothing planned for this day."
    let onAdd: () -> Void

    var body: some View {
        VStack(spacing: 0) {
            Text(title).font(.system(size: 18, weight: .heavy))
            Text(message)
                .font(.system(size: 14))
                .foregroundStyle(Tokens.Color.textSecondary)
                .padding(.top, 4)
            Button(action: onAdd) {
                Text("Add Event")
                    .font(.system(size: 16, weight: .bold))
                    .foregroundStyle(.white)
                    .padding(.horizontal, 22)
                    .frame(height: 44)
                    .background(Tokens.Color.textPrimary, in: Capsule())
            }
            .buttonStyle(.plain)
            .padding(.top, 14)
        }
        .padding(.vertical, 26)
        .padding(.horizontal, 20)
        .frame(maxWidth: .infinity)
        .cardStyle()
    }
}
