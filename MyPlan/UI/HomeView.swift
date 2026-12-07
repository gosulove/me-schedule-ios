import SwiftUI
import SwiftData

/// Home: next event (or same-time cards), Anytime events, then all upcoming events.
struct HomeView: View {
    @Environment(AppState.self) private var app
    @Environment(\.modelContext) private var context
    @State private var confirm: DoneTarget?
    /// True while the list is scrolled under the pinned top area (shows the soft shadow below it).
    @State private var scrolled = false
    @Query(sort: \Event.start) private var events: [Event]
    @Query(sort: \Tag.sortOrder) private var tags: [Tag]

    private let onMonth: () -> Void
    private let onSettings: () -> Void
    private let onPast: () -> Void

    init(onMonth: @escaping () -> Void = {}, onSettings: @escaping () -> Void = {}, onPast: @escaping () -> Void = {}) {
        self.onMonth = onMonth
        self.onSettings = onSettings
        self.onPast = onPast
    }

    var body: some View {
        // Re-evaluated every few seconds so cards move to Past and texts count down on their own.
        TimelineView(.periodic(from: .now, by: 15)) { timeline in
            let now = AppClock.fixedNow ?? timeline.date
            let parts = DateLogic.partition(events, now: now)
            VStack(spacing: 0) {
                // Title, date, buttons and the Urgent card stay put; everything else scrolls below them.
                VStack(spacing: 0) {
                    header(now: now, bottom: parts.urgent.isEmpty ? 14 : 12)
                    if !parts.urgent.isEmpty {
                        UrgentCard(events: parts.urgent, now: now,
                                   onOpen: { app.openEdit($0) },
                                   onDone: { confirm = DoneTarget(event: $0, kind: .done) })
                    }
                }
                .background {
                    Tokens.Color.background
                        .ignoresSafeArea(edges: .top)
                        .shadow(color: Color(.sRGB, red: 40 / 255, green: 35 / 255, blue: 70 / 255,
                                             opacity: scrolled ? 0.12 : 0),
                                radius: 7, x: 0, y: 8)
                }
                .zIndex(1)
                content(parts: parts, now: now)
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
            .background(Tokens.Color.background.ignoresSafeArea())
        }
        .toolbar(.hidden, for: .navigationBar)
        .doneAlert($confirm) { DoneActions.perform($0, in: context) }
        .task {
            #if DEBUG
            let args = CommandLine.arguments
            if let i = args.firstIndex(of: "-ShowScreen"), i + 1 < args.count, args[i + 1] == "done-confirm",
               let lunch = events.first(where: { $0.title == "Lunch with Client" }) {
                try? await Task.sleep(nanoseconds: 800_000_000)
                confirm = DoneTarget(event: lunch, kind: .done)
            }
            #endif
        }
    }

    private func header(now: Date, bottom: CGFloat) -> some View {
        HStack(alignment: .top) {
            VStack(alignment: .leading, spacing: 0) {
                Text("My Plan")
                    .font(Tokens.Font.screenTitle)
                    .foregroundStyle(Tokens.Color.textPrimary)
                Button {
                    app.select(now)
                    onMonth()
                } label: {
                    Text("\(Fmt.headerDate.string(from: now)) ›")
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
        .padding(.bottom, bottom)
    }

    @ViewBuilder
    private func content(parts: (urgent: [Event], upcoming: [Event], past: [Event], anytime: [Event]), now: Date) -> some View {
        let next = DateLogic.nextGroup(upcoming: parts.upcoming)

        ScrollView {
            VStack(spacing: 0) {
                if next.group.count == 1, let hero = next.group.first {
                    HeroCard(event: hero, tags: hero.resolvedTags(in: tags), now: now,
                             onDone: { confirm = DoneTarget(event: hero, kind: .done) })
                        .padding(.horizontal, Tokens.Spacing.pageMargin)
                        .onTapGesture { app.openEdit(hero) }
                } else if next.group.count > 1 {
                    SameTimeSection(events: next.group, tags: tags, now: now, onOpen: { app.openEdit($0) },
                                    onDone: { confirm = DoneTarget(event: $0, kind: .done) })
                }
                if !parts.anytime.isEmpty {
                    HStack(alignment: .firstTextBaseline) {
                        Text("Anytime").font(.system(size: 20, weight: .bold))
                        Spacer()
                        Text("\(parts.anytime.count)")
                            .font(.system(size: 15, weight: .semibold))
                            .foregroundStyle(Tokens.Color.textSecondary)
                    }
                    .padding(.horizontal, 24)
                    .padding(.top, 14)
                    .padding(.bottom, 8)
                    AnytimeGrid(events: parts.anytime, tags: tags, onOpen: { app.openEdit($0) },
                                onDone: { confirm = DoneTarget(event: $0, kind: .done) })
                        .padding(.horizontal, Tokens.Spacing.pageMargin)
                }
                HStack(alignment: .firstTextBaseline) {
                    Text("All Upcoming").font(.system(size: 20, weight: .bold))
                    Spacer()
                    Button(action: onPast) {
                        Text("Past ›")
                            .font(.system(size: 15, weight: .semibold))
                            .foregroundStyle(Tokens.Color.link)
                            .frame(minHeight: 44)
                            .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                }
                .padding(.horizontal, 24)
                .padding(.top, 8)
                .padding(.bottom, 2)

                if parts.upcoming.isEmpty {
                    NoEventsCard(title: "No upcoming events", message: "Nothing planned yet.", onAdd: { app.openNew() })
                        .padding(.horizontal, Tokens.Spacing.pageMargin)
                        .padding(.top, 8)
                } else {
                    VStack(spacing: 10) {
                        ForEach(next.rest, id: \.uid) { event in
                            EventListCard(
                                event: event,
                                tags: tags,
                                detail: Fmt.blockLine(event, trailing: DateLogic.relativeText(event, now: now), now: now),
                                onOpen: { app.openEdit(event) },
                                onAction: { confirm = DoneTarget(event: event, kind: .done) }
                            )
                        }
                    }
                    .padding(.horizontal, Tokens.Spacing.pageMargin)
                    .padding(.top, 8)
                }
            }
            .padding(.top, parts.urgent.isEmpty ? 2 : 12)
            .padding(.bottom, 24)
            .background(alignment: .top) {
                GeometryReader { g in
                    Color.clear.preference(key: HomeScrollOffsetKey.self, value: g.frame(in: .named("homeScroll")).minY)
                }
            }
        }
        // The scroll view clips at its top edge, so rows never draw over the pinned area above.
        .coordinateSpace(name: "homeScroll")
        .onPreferenceChange(HomeScrollOffsetKey.self) { scrolled = $0 < -1 }
    }
}

private struct HomeScrollOffsetKey: PreferenceKey {
    static let defaultValue: CGFloat = 0
    static func reduce(value: inout CGFloat, nextValue: () -> CGFloat) { value = nextValue() }
}
