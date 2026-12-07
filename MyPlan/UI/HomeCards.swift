import SwiftUI

/// Main card on Home (design 01), always the next event: tag-coloured gradient, white text.
struct HeroCard: View {
    let event: Event
    let tags: [Tag]
    let now: Date
    let onDone: () -> Void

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
                DoneCircle(kind: .done, size: 46, color: .white, glyph: .white, action: onDone)
            }
            .frame(minHeight: 46)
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

enum DoneKind { case done, undo }

/// Done circle (and the `↩` circle in Past). Tapping it never opens the event.
struct DoneCircle: View {
    let kind: DoneKind
    var size: CGFloat = 44
    var color: Color = Color(hex: 0xB4B4BC)
    var glyph: Color = Color(hex: 0xB4B4BC)
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            ZStack {
                Circle().strokeBorder(color, lineWidth: 2)
                Image(systemName: kind == .done ? "checkmark" : "arrow.uturn.left")
                    .font(.system(size: size * 0.4, weight: .bold))
                    .foregroundStyle(glyph)
            }
            .frame(width: size, height: size)
            // Tap area of at least 44 x 44.
            .contentShape(Rectangle().inset(by: min(0, size - 44) / 2))
        }
        .buttonStyle(.plain)
        .accessibilityLabel(kind == .done ? "Mark as done" : "Undo")
    }
}

/// Date-block list card for All Upcoming and Past (designs 01, 10): tag-coloured date block on the left,
/// up to three text lines, Done (or `↩`) circle on the right. No tag pill, no tag icon beside the text.
struct EventListCard: View {
    let event: Event
    let tags: [Tag]
    /// Second line; for finished events in Past it is `Done · Today` (shown green with a check).
    let detail: String
    var detailIsDone: Bool = false
    var kind: DoneKind = .done
    let onOpen: () -> Void
    let onAction: () -> Void

    var body: some View {
        let tag = event.resolvedTags(in: tags).first
        let gradient = tag.map { Tokens.gradient(forColourHex: $0.colourHex) } ?? Tokens.noTagGradient
        HStack(spacing: 14) {
            dateBlock(gradient: gradient, icon: tag?.icon ?? "calendar")
            VStack(alignment: .leading, spacing: 0) {
                Text(event.title).font(.system(size: 16, weight: .heavy)).lineLimit(1)
                if detailIsDone {
                    Text("✓ \(detail)").font(.system(size: 13, weight: .bold))
                        .foregroundStyle(Color(hex: 0x1F7A42)).lineLimit(1).padding(.top, 2)
                } else {
                    Text(detail).font(.system(size: 13)).foregroundStyle(Tokens.Aux.subtle)
                        .lineLimit(1).padding(.top, 2)
                }
                if !event.notes.isEmpty {
                    // One line only; line breaks read as spaces.
                    Text(event.notes.replacingOccurrences(of: "\n", with: " "))
                        .font(.system(size: 13))
                        .foregroundStyle(Tokens.Color.textPrimary)
                        .lineLimit(1)
                        .padding(.top, 2)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            DoneCircle(kind: kind, size: 34, color: Color(hex: 0xB4B4BC),
                       glyph: kind == .undo ? Tokens.Color.textPrimary : Color(hex: 0xB4B4BC), action: onAction)
        }
        .padding(.leading, 10)
        .padding(.trailing, 14)
        .padding(.vertical, 10)
        .frame(maxWidth: .infinity)
        .contentShape(Rectangle())
        .onTapGesture(perform: onOpen)
        .cardStyle(cornerRadius: 20)
        .accessibilityElement(children: .contain)
    }

    private func dateBlock(gradient: LinearGradient, icon: String) -> some View {
        ZStack {
            RoundedRectangle(cornerRadius: 14, style: .continuous).fill(gradient)
            if event.hasDate {
                VStack(spacing: 0) {
                    Text(Fmt.dayNumber.string(from: event.start))
                        .font(.system(size: 23, weight: .heavy))
                    Text(Fmt.monthShort.string(from: event.start).uppercased())
                        .font(.system(size: 11, weight: .bold))
                }
                .foregroundStyle(.white)
            } else {
                // A finished No date event has no date to show: tag icon instead.
                IconImage(name: icon, size: 26, tint: .white)
            }
        }
        .frame(width: 58, height: 62)
    }
}

/// Pinned red card for Urgent events (designs 01, 17). One event: one card with its full status.
/// Several: one card with a row per event (three rows high, then it scrolls inside the card).
struct UrgentCard: View {
    let events: [Event]
    let now: Date
    let onOpen: (Event) -> Void
    let onDone: (Event) -> Void

    private let rowHeight: CGFloat = 49

    var body: some View {
        Group {
            if events.count == 1, let e = events.first { single(e) } else { several }
        }
        .foregroundStyle(.white)
        .background {
            RoundedRectangle(cornerRadius: 20, style: .continuous)
                .fill(Tokens.Color.urgent)
                .shadow(color: Tokens.Color.urgentShadow, radius: 10, x: 0, y: 8)
        }
        .padding(.horizontal, Tokens.Spacing.pageMargin)
    }

    private func single(_ e: Event) -> some View {
        HStack(spacing: 12) {
            IconImage(name: "urgent", size: 22, tint: .white)
            VStack(alignment: .leading, spacing: 0) {
                Text("URGENT").font(.system(size: 11, weight: .heavy)).tracking(0.8).opacity(0.9)
                Text(e.title).font(.system(size: 17, weight: .heavy)).lineLimit(1)
                Text(DateLogic.urgentStatus(e, now: now, short: false))
                    .font(.system(size: 12)).opacity(0.9).lineLimit(1)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            DoneCircle(kind: .done, size: 36, color: .white, glyph: .white) { onDone(e) }
        }
        .padding(.top, 12).padding(.bottom, 12).padding(.leading, 16).padding(.trailing, 14)
        .contentShape(Rectangle())
        .onTapGesture { onOpen(e) }
    }

    private var several: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack(spacing: 8) {
                IconImage(name: "urgent", size: 18, tint: .white)
                Text("URGENT · \(events.count)").font(.system(size: 12, weight: .heavy)).tracking(0.8)
            }
            .padding(.bottom, 6)
            ScrollView {
                VStack(spacing: 0) {
                    ForEach(events, id: \.uid) { e in
                        VStack(spacing: 0) {
                            Rectangle().fill(Color.white.opacity(0.3)).frame(height: 1)
                            HStack(spacing: 10) {
                                Text(e.title).font(.system(size: 16, weight: .heavy)).lineLimit(1)
                                    .frame(maxWidth: .infinity, alignment: .leading)
                                Text(DateLogic.urgentStatus(e, now: now, short: true))
                                    .font(.system(size: 12)).opacity(0.9).lineLimit(1).fixedSize()
                                DoneCircle(kind: .done, size: 30, color: .white, glyph: .white) { onDone(e) }
                            }
                            .frame(height: rowHeight - 1)
                        }
                        .contentShape(Rectangle())
                        .onTapGesture { onOpen(e) }
                    }
                }
            }
            .frame(height: rowHeight * CGFloat(min(events.count, 3)))
        }
        .padding(.top, 12).padding(.horizontal, 16).padding(.bottom, 4)
    }
}

/// Anytime: two-column tiles with a tag-coloured top edge (design 01).
struct AnytimeGrid: View {
    let events: [Event]
    let tags: [Tag]
    let onOpen: (Event) -> Void
    let onDone: (Event) -> Void

    private let columns = [GridItem(.flexible(), spacing: 10), GridItem(.flexible(), spacing: 10)]

    var body: some View {
        LazyVGrid(columns: columns, spacing: 10) {
            ForEach(events, id: \.uid) { tile($0) }
        }
    }

    private func tile(_ event: Event) -> some View {
        let tag = event.resolvedTags(in: tags).first
        let colour = tag.map { Color(hexString: $0.colourHex) } ?? Tokens.LargeIcon.noTagTint
        return VStack(alignment: .leading, spacing: 0) {
            HStack {
                IconImage(name: tag?.icon ?? "calendar", size: 23, tint: colour)
                Spacer(minLength: 4)
                DoneCircle(kind: .done, size: 34) { onDone(event) }
            }
            Text(event.title).font(.system(size: 15, weight: .heavy)).lineLimit(1).padding(.top, 8)
            if !event.notes.isEmpty {
                Text(event.notes.replacingOccurrences(of: "\n", with: " "))
                    .font(.system(size: 13)).foregroundStyle(Tokens.Aux.subtle).lineLimit(1).padding(.top, 3)
            }
            Spacer(minLength: 0)
        }
        .padding(.top, 19)
        .padding(.horizontal, 14)
        .padding(.bottom, 14)
        .frame(height: 116)
        .frame(maxWidth: .infinity)
        .background {
            RoundedRectangle(cornerRadius: 20, style: .continuous)
                .fill(Tokens.Color.surface)
                .shadow(color: Tokens.Shadow.cardColor, radius: Tokens.Shadow.cardBlur / 2, x: 0, y: Tokens.Shadow.cardY)
        }
        .overlay(alignment: .top) {
            Rectangle().fill(colour).frame(height: 5)
                .frame(maxHeight: .infinity, alignment: .top)
                .clipShape(RoundedRectangle(cornerRadius: 20, style: .continuous))
        }
        .contentShape(Rectangle())
        .onTapGesture { onOpen(event) }
    }
}

/// Several events start at the same minute (design 13): header plus side-by-side cards.
/// Two cards share the width; three or more scroll sideways.
struct SameTimeSection: View {
    let events: [Event]
    let tags: [Tag]
    let now: Date
    let onOpen: (Event) -> Void
    let onDone: (Event) -> Void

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
        return VStack(alignment: .leading, spacing: 0) {
                HStack(alignment: .top) {
                    IconImage(name: tag?.icon ?? "calendar", size: 26, tint: .white)
                    Spacer(minLength: 4)
                    DoneCircle(kind: .done, size: 34, color: .white, glyph: .white) { onDone(event) }
                }
                Text(event.title)
                    .font(.system(size: 18, weight: .heavy))
                    .lineLimit(2)
                    .multilineTextAlignment(.leading)
                    .padding(.top, 8)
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
            .onTapGesture { onOpen(event) }
    }
}
