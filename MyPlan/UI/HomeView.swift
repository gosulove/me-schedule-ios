import SwiftUI
import SwiftData

struct HomeView: View {
    @Environment(AppState.self) private var app
    @Query(sort: \Event.start) private var events: [Event]
    @Query(sort: \Tag.sortOrder) private var tags: [Tag]

    private let onMonth: () -> Void
    private let onSettings: () -> Void

    init(onMonth: @escaping () -> Void = {}, onSettings: @escaping () -> Void = {}) {
        self.onMonth = onMonth
        self.onSettings = onSettings
    }

    var body: some View {
        TimelineView(.periodic(from: .now, by: 30)) { timeline in
            let now = AppClock.fixedNow ?? timeline.date
            VStack(spacing: 0) {
                header
                weekStrip
                content(now: now)
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
            .background(Tokens.Color.background.ignoresSafeArea())
        }
        .toolbar(.hidden, for: .navigationBar)
    }

    private var header: some View {
        HStack(alignment: .top) {
            VStack(alignment: .leading, spacing: 0) {
                Text("My Plan")
                    .font(Tokens.Font.screenTitle)
                    .foregroundStyle(Tokens.Color.textPrimary)
                Button(action: onMonth) {
                    Text("\(Fmt.headerDate.string(from: app.selectedDate)) ›")
                        .font(.system(size: 18))
                        .foregroundStyle(Tokens.Color.textPrimary)
                }
                .buttonStyle(.plain)
            }
            Spacer(minLength: 8)
            HStack(spacing: 10) {
                CircleIconButton(icon: "sliders", label: "Settings", action: onSettings)
                CircleIconButton(icon: "plus", label: "New event", action: { app.openNew() })
            }
        }
        .padding(.horizontal, Tokens.Spacing.pageMargin)
        .padding(.top, 8)
    }

    private var weekStrip: some View {
        let days = DateLogic.weekDays(containing: app.selectedDate)
        return HStack(spacing: 0) {
            ForEach(days, id: \.self) { day in
                let selected = DateLogic.isSameDay(day, app.selectedDate)
                Button { app.select(day) } label: {
                    VStack(spacing: 10) {
                        Text(Fmt.weekday.string(from: day)).font(.system(size: 15))
                        Text(Fmt.dayNumber.string(from: day)).font(.system(size: 15, weight: .semibold))
                    }
                    .foregroundStyle(selected ? Color.white : Tokens.Color.textPrimary)
                    .frame(width: 46, height: 70)
                    .background(selected ? Tokens.Color.textPrimary : Color.clear,
                                in: RoundedRectangle(cornerRadius: Tokens.Radius.weekDay, style: .continuous))
                }
                .buttonStyle(.plain)
                .frame(maxWidth: .infinity)
                .accessibilityLabel("\(Fmt.weekday.string(from: day)) \(Fmt.dayNumber.string(from: day))")
            }
        }
        .padding(.horizontal, Tokens.Spacing.pageMargin)
        .padding(.top, 12)
        .padding(.bottom, 14)
        .contentShape(Rectangle())
        .gesture(
            DragGesture(minimumDistance: 30).onEnded { value in
                if value.translation.width < -40 { app.moveWeek(by: 1) }
                else if value.translation.width > 40 { app.moveWeek(by: -1) }
            }
        )
    }

    @ViewBuilder
    private func content(now: Date) -> some View {
        let day = app.selectedDate
        let dayEvents = events.filter { DateLogic.occurs($0, on: day) }
        let isToday = DateLogic.isSameDay(day, now)
        let ring: RingInfo<Event>? = isToday ? DateLogic.ringInfo(events: dayEvents, now: now) : nil
        let rest = dayEvents.filter { $0.uid != ring?.item.uid }
        let largeUID: UUID? = isToday
            ? rest.first(where: { $0.allDay || $0.end > now })?.uid
            : rest.first?.uid

        ScrollView {
            VStack(spacing: Tokens.Spacing.cardGapHome) {
                if let ring {
                    RingCard(info: ring, tags: ring.item.resolvedTags(in: tags))
                        .onTapGesture { app.openEdit(ring.item) }
                }
                if dayEvents.isEmpty {
                    NoEventsCard(onAdd: { app.openNew() })
                }
                ForEach(rest, id: \.uid) { event in
                    if event.uid == largeUID {
                        LargeEventCard(event: event, tags: event.resolvedTags(in: tags),
                                       onOpen: { app.openEdit(event) },
                                       onEdit: { app.openEdit(event) },
                                       onDelete: { app.requestDelete(event) })
                    } else {
                        CompactEventCard(event: event, tags: event.resolvedTags(in: tags),
                                         onOpen: { app.openEdit(event) })
                    }
                }
            }
            .padding(.horizontal, Tokens.Spacing.pageMargin)
            .padding(.top, 2)
            .padding(.bottom, 24)
        }
        .scrollClipDisabled()
    }
}
