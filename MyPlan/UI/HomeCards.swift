import SwiftUI

/// Main card on Home (design 01), always the next event: tag-coloured gradient, white text.
struct HeroCard: View {
    let event: Event
    let tags: [Tag]
    let now: Date

    var body: some View {
        let first = tags.first
        let gradient = first.map { Tokens.gradient(forColourHex: $0.colourHex) } ?? Tokens.noTagGradient
        let glow = (first.map { Color(hexString: $0.colourHex) } ?? Tokens.LargeIcon.noTagTint).opacity(0.30)
        VStack(alignment: .leading, spacing: 0) {
            HStack {
                Text("NEXT UP").font(.system(size: 13, weight: .bold))
                Spacer(minLength: 8)
                Text(DateLogic.relativeText(event, now: now))
                    .font(.system(size: 13, weight: .bold))
                    .padding(.horizontal, 12)
                    .padding(.vertical, 4)
                    .background(Color.white.opacity(0.25), in: Capsule())
            }
            Text(event.title)
                .font(.system(size: 26, weight: .heavy))
                .lineLimit(2)
                .padding(.top, 10)
                .padding(.bottom, 8)
            Text(DateLogic.heroDateLine(event, now: now)).font(.system(size: 15))
            HStack(alignment: .bottom) {
                if !event.location.isEmpty {
                    Text(event.location).font(.system(size: 15)).lineLimit(2)
                }
                Spacer(minLength: 8)
                IconImage(name: first?.icon ?? "calendar", size: 34, tint: .white)
            }
            .frame(minHeight: 34)
            .padding(.top, 10)
            if !event.notes.isEmpty {
                Rectangle().fill(Color.white.opacity(0.3)).frame(height: 1)
                    .padding(.vertical, 10)
                Text(event.notes)
                    .font(.system(size: 15))
                    .lineSpacing(3)
                    .lineLimit(2)
                    .truncationMode(.tail)
            }
        }
        .foregroundStyle(.white)
        .padding(.horizontal, 20)
        .padding(.vertical, 18)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background {
            RoundedRectangle(cornerRadius: Tokens.Radius.card, style: .continuous)
                .fill(gradient)
                .shadow(color: glow, radius: 11, x: 0, y: 10)
        }
        .contentShape(Rectangle())
    }
}

/// List card for All Upcoming and Past: icon in the tag colour, three text lines, first tag pill.
struct EventListCard: View {
    let title: String
    let topLine: String
    let bottomLine: String
    let tags: [Tag]
    var note: String = ""
    /// Anytime cards: dashed border, no shadow, 86 pt; the note is passed as `bottomLine`.
    var dashed: Bool = false
    let onOpen: () -> Void

    var body: some View {
        let first = tags.first
        Button(action: onOpen) {
            HStack(spacing: 12) {
                ZStack {
                    Circle().fill(Tokens.Aux.chipFill)
                    IconImage(name: first?.icon ?? "calendar", size: 24,
                              tint: first.map { Color(hexString: $0.colourHex) } ?? Tokens.LargeIcon.noTagTint)
                }
                .frame(width: 44, height: 44)
                VStack(alignment: .leading, spacing: 0) {
                    Text(topLine).font(.system(size: 13)).foregroundStyle(Tokens.Aux.subtle).lineLimit(1)
                    Text(title).font(.system(size: 17, weight: .heavy)).lineLimit(1)
                    if !bottomLine.isEmpty {
                        Text(bottomLine).font(.system(size: 13)).foregroundStyle(Tokens.Aux.subtle).lineLimit(1)
                    }
                    if !note.isEmpty {
                        // One line only; line breaks read as spaces.
                        Text(note.replacingOccurrences(of: "\n", with: " "))
                            .font(.system(size: 14))
                            .foregroundStyle(Tokens.Color.textPrimary)
                            .lineLimit(1)
                            .padding(.top, 5)
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                if let first {
                    TagPill(title: first.name, gradient: Tokens.gradient(forColourHex: first.colourHex),
                            height: 26, fontSize: 13, hPadding: 12)
                }
            }
            .padding(.horizontal, 16)
            .frame(height: note.isEmpty ? 86 : 110)
            .frame(maxWidth: .infinity)
            .contentShape(Rectangle())
            .modifier(CardBackground(dashed: dashed))
        }
        .buttonStyle(.plain)
    }
}

private struct CardBackground: ViewModifier {
    let dashed: Bool
    func body(content: Content) -> some View {
        if dashed {
            content
                .background(Tokens.Color.surface, in: RoundedRectangle(cornerRadius: Tokens.Radius.card, style: .continuous))
                .overlay(
                    RoundedRectangle(cornerRadius: Tokens.Radius.card, style: .continuous)
                        .strokeBorder(Color(hex: 0xB4B4BC), style: StrokeStyle(lineWidth: 2, dash: [7, 5]))
                )
        } else {
            content.cardStyle()
        }
    }
}

/// Several events start at the same minute (design 13): header plus side-by-side cards.
/// Two cards share the width; three or more scroll sideways.
struct SameTimeSection: View {
    let events: [Event]
    let tags: [Tag]
    let now: Date
    let onOpen: (Event) -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            VStack(alignment: .leading, spacing: 6) {
                HStack {
                    Text("NEXT UP · \(events.count) EVENTS").font(.system(size: 13, weight: .bold))
                    Spacer(minLength: 8)
                    Text(DateLogic.relativeText(events[0], now: now))
                        .font(.system(size: 13, weight: .bold))
                        .foregroundStyle(.white)
                        .padding(.horizontal, 12)
                        .padding(.vertical, 4)
                        .background(Tokens.Color.textPrimary, in: Capsule())
                }
                Text(DateLogic.heroDateLine(events[0], now: now))
                    .font(.system(size: 22, weight: .heavy))
            }
            .padding(.horizontal, 24)

            if events.count == 2 {
                HStack(spacing: 10) {
                    ForEach(events, id: \.uid) { card($0, width: nil) }
                }
                .padding(.horizontal, Tokens.Spacing.pageMargin)
            } else {
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 10) {
                        ForEach(events, id: \.uid) { card($0, width: 158) }
                    }
                    .padding(.horizontal, Tokens.Spacing.pageMargin)
                    .padding(.vertical, 14)
                }
                .padding(.vertical, -14)
                .scrollClipDisabled()
            }
        }
    }

    private func card(_ event: Event, width: CGFloat?) -> some View {
        let tag = event.resolvedTags(in: tags).first
        let gradient = tag.map { Tokens.gradient(forColourHex: $0.colourHex) } ?? Tokens.noTagGradient
        let glow = Color(red: 40 / 255, green: 60 / 255, blue: 160 / 255).opacity(0.22)
        return Button { onOpen(event) } label: {
            VStack(alignment: .leading, spacing: 0) {
                IconImage(name: tag?.icon ?? "calendar", size: 26, tint: .white)
                Text(event.title)
                    .font(.system(size: 18, weight: .heavy))
                    .lineLimit(2)
                    .multilineTextAlignment(.leading)
                    .padding(.top, 12)
                if !event.location.isEmpty {
                    Text(event.location).font(.system(size: 13)).lineLimit(1).padding(.top, 4)
                }
                Spacer(minLength: 0)
                if !event.notes.isEmpty {
                    Rectangle().fill(Color.white.opacity(0.3)).frame(height: 1).padding(.bottom, 8)
                    Text(event.notes).font(.system(size: 13)).lineLimit(2).multilineTextAlignment(.leading)
                }
            }
            .foregroundStyle(.white)
            .padding(.horizontal, 16)
            .padding(.vertical, 15)
            .frame(width: width, height: 210, alignment: .topLeading)
            .frame(maxWidth: width == nil ? .infinity : nil, alignment: .topLeading)
            .background {
                RoundedRectangle(cornerRadius: Tokens.Radius.card, style: .continuous)
                    .fill(gradient)
                    .shadow(color: glow, radius: 9, x: 0, y: 8)
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }
}
