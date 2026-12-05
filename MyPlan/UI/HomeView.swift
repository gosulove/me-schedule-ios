import SwiftUI
import SwiftData

/// Home: next event (or same-time cards), Anytime events, then all upcoming events.
struct HomeView: View {
    @Environment(AppState.self) private var app
    @Environment(\.modelContext) private var context
    @State private var confirm: DoneTarget?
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
            VStack(spacing: 0) {
                header(now: now)
                content(now: now)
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

    private func header(now: Date) -> some View {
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
        .padding(.bottom, 14)
    }

    @ViewBuilder
    private func content(now: Date) -> some View {
        let parts = DateLogic.partition(events, now: now)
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
                    VStack(spacing: 12) {
                        ForEach(next.rest, id: \.uid) { event in
                            EventListCard(
                                title: event.title,
                                topLine: Fmt.listLine(event),
                                bottomLine: DateLogic.relativeText(event, now: now),
                                tags: event.resolvedTags(in: tags),
                                note: event.notes,
                                onOpen: { app.openEdit(event) },
                                onAction: { confirm = DoneTarget(event: event, kind: .done) }
                            )
                        }
                    }
                    .padding(.horizontal, Tokens.Spacing.pageMargin)
                    .padding(.top, 8)
                }
            }
            .padding(.top, 2)
            .padding(.bottom, 24)
        }
        .scrollClipDisabled()
    }
}
