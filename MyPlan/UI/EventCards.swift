import SwiftUI

/// Icon + tint for an event: first tag's icon, or a grey calendar when it has no tag.
private func iconLook(_ tags: [Tag]) -> (name: String, tint: Color) {
    if let first = tags.first { return (first.icon, Tokens.Color.textPrimary) }
    return ("calendar", Tokens.LargeIcon.noTagTint)
}

private struct IconBadge: View {
    let tags: [Tag]
    var body: some View {
        let look = iconLook(tags)
        IconImage(name: look.name, size: 18, tint: look.tint)
            .padding(4)
            .background(Tokens.Aux.chipFill, in: RoundedRectangle(cornerRadius: 9, style: .continuous))
    }
}

struct RingCard: View {
    let info: RingInfo<Event>
    let tags: [Tag]

    private var timeText: String {
        info.kind == .live ? Fmt.time.string(from: AppClock.now()) : Fmt.time.string(from: info.item.start)
    }

    var body: some View {
        let look = iconLook(tags)
        HStack(spacing: 16) {
            RingView(
                progress: info.progress,
                caption: info.kind == .live ? "NOW" : "NEXT",
                time: timeText,
                note: info.kind == .live ? Fmt.left(info.minutes) : Fmt.until(info.minutes)
            )
            VStack(alignment: .leading, spacing: 0) {
                HStack(spacing: 6) {
                    Text(info.item.title)
                        .font(Tokens.Font.heroTitle)
                        .lineLimit(1)
                    IconImage(name: look.name, size: 24, tint: look.tint)
                }
                if !info.item.location.isEmpty {
                    Text(info.item.location)
                        .font(.system(size: 16))
                        .lineLimit(1)
                        .padding(.top, 4)
                }
                HStack(spacing: 6) {
                    if info.kind == .live {
                        TagPill(title: "Live", gradient: Tokens.liveGradient, height: 36, fontSize: 14, hPadding: 14)
                    }
                    if tags.count >= 2 {
                        TagPill(title: tags[1].name, gradient: Tokens.gradient(forColourHex: tags[1].colourHex),
                                height: 36, fontSize: 14, hPadding: 14)
                    }
                }
                .padding(.top, 22)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .padding(.leading, 16)
        .padding(.trailing, 10)
        .frame(height: 188)
        .frame(maxWidth: .infinity)
        .cardStyle()
    }
}

struct RingView: View {
    let progress: Double
    let caption: String
    let time: String
    let note: String

    var body: some View {
        ZStack {
            Circle().stroke(Tokens.Color.ringTrack, lineWidth: 11)
            if progress > 0.005 {
                Circle().trim(from: 0, to: progress)
                    .rotation(.degrees(-90))
                    .stroke(
                        LinearGradient(colors: [Tokens.Color.ringStart, Tokens.Color.ringEnd],
                                       startPoint: .top, endPoint: .bottom),
                        style: StrokeStyle(lineWidth: 11, lineCap: .round)
                    )
            }
            VStack(spacing: 4) {
                Text(caption).font(.system(size: 13))
                Text(time).font(.system(size: 30, weight: .bold))
                Text(note).font(.system(size: 12)).foregroundStyle(Tokens.Aux.ringNote)
            }
        }
        .frame(width: 132, height: 132)
        .frame(width: 150, height: 150)
    }
}

struct LargeEventCard: View {
    let event: Event
    let tags: [Tag]
    let onOpen: () -> Void
    let onEdit: () -> Void
    let onDelete: () -> Void

    var body: some View {
        ZStack(alignment: .topTrailing) {
            VStack(alignment: .leading, spacing: 0) {
                HStack(spacing: 8) {
                    Text(Fmt.timeRange(event)).font(.system(size: 17))
                    IconBadge(tags: tags)
                }
                Text(event.title)
                    .font(Tokens.Font.cardTitleLarge)
                    .lineLimit(1)
                    .padding(.top, 6)
                if !event.location.isEmpty {
                    Text(event.location).font(.system(size: 16)).lineLimit(1).padding(.top, 2)
                }
                if let first = tags.first {
                    TagPill(title: first.name, gradient: Tokens.gradient(forColourHex: first.colourHex))
                        .padding(.top, 12)
                }
            }
            .padding(.horizontal, 20)
            .padding(.top, 18)
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
            .contentShape(Rectangle())
            .onTapGesture(perform: onOpen)

            Menu {
                Button("Edit", action: onEdit)
                Button("Delete", role: .destructive, action: onDelete)
            } label: {
                ZStack {
                    Circle().fill(Tokens.Aux.chipFill)
                    IconImage(name: "more", size: 22)
                }
                .frame(width: 44, height: 44)
            }
            .accessibilityLabel("More actions")
            .padding(.top, 14)
            .padding(.trailing, 14)
        }
        .frame(height: 176)
        .cardStyle()
    }
}

struct CompactEventCard: View {
    let event: Event
    let tags: [Tag]
    let onOpen: () -> Void

    var body: some View {
        let look = iconLook(tags)
        Button(action: onOpen) {
            HStack(spacing: 14) {
                ZStack {
                    Circle().fill(Tokens.Aux.chipFill)
                    IconImage(name: look.name, size: 24, tint: look.tint)
                }
                .frame(width: 44, height: 44)
                VStack(alignment: .leading, spacing: 0) {
                    Text(Fmt.timeRange(event)).font(.system(size: 14)).foregroundStyle(Tokens.Aux.timeText)
                    Text(event.title).font(Tokens.Font.cardTitle).lineLimit(1)
                    if !event.location.isEmpty {
                        Text(event.location).font(Tokens.Font.caption)
                            .foregroundStyle(Tokens.Color.textSecondary).lineLimit(1)
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                if let first = tags.first {
                    TagPill(title: first.name, gradient: Tokens.gradient(forColourHex: first.colourHex),
                            height: 28, fontSize: 13, hPadding: 12)
                }
            }
            .padding(.horizontal, 18)
            .frame(height: 91)
            .frame(maxWidth: .infinity)
            .contentShape(Rectangle())
            .cardStyle()
        }
        .buttonStyle(.plain)
    }
}
