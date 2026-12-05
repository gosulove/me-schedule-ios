import SwiftUI
import SwiftData

/// Finished and elapsed events, newest arrival first (design 10).
struct PastView: View {
    @Environment(AppState.self) private var app
    @Environment(\.dismiss) private var dismiss
    @Environment(\.modelContext) private var context
    @State private var confirm: DoneTarget?
    @Query(sort: \Event.start) private var events: [Event]
    @Query(sort: \Tag.sortOrder) private var tags: [Tag]

    var body: some View {
        TimelineView(.periodic(from: .now, by: 30)) { timeline in
            let now = AppClock.fixedNow ?? timeline.date
            let past = DateLogic.partition(events, now: now).past
            VStack(spacing: 0) {
                HStack {
                    CircleIconButton(icon: "chevron-left", label: "Back to My Plan", size: 44) { dismiss() }
                    Spacer()
                }
                .padding(.horizontal, 20)
                .padding(.top, 8)

                Text("Past")
                    .font(Tokens.Font.settingsTitle)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(.horizontal, 22)
                    .padding(.top, 14)
                    .padding(.bottom, 18)

                ScrollView {
                    if past.isEmpty {
                        Text("No past events")
                            .font(.system(size: 17))
                            .foregroundStyle(Tokens.Color.textSecondary)
                            .frame(maxWidth: .infinity)
                            .padding(.top, 40)
                    } else {
                        VStack(spacing: 12) {
                            ForEach(past, id: \.uid) { event in
                                EventListCard(
                                    title: event.title,
                                    topLine: Fmt.pastLine(event),
                                    bottomLine: event.doneAt != nil
                                        ? "Done · \(DateLogic.pastText(event, now: now))"
                                        : DateLogic.pastText(event, now: now),
                                    bottomIsDone: event.doneAt != nil,
                                    tags: event.resolvedTags(in: tags),
                                    note: event.notes,
                                    kind: .undo,
                                    onOpen: { app.openEdit(event) },
                                    onAction: { confirm = DoneTarget(event: event, kind: .undo) }
                                )
                            }
                        }
                        .padding(.horizontal, Tokens.Spacing.pageMargin)
                        .padding(.bottom, 24)
                    }
                }
                .scrollClipDisabled()
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
            .background(Tokens.Color.background.ignoresSafeArea())
        }
        .toolbar(.hidden, for: .navigationBar)
        .background(SwipeBackEnabler())
        .doneAlert($confirm) { DoneActions.perform($0, in: context) }
        .task {
            #if DEBUG
            let args = CommandLine.arguments
            if let i = args.firstIndex(of: "-ShowScreen"), i + 1 < args.count, args[i + 1] == "undo-confirm",
               let sync = events.first(where: { $0.title == "Team Sync" }) {
                try? await Task.sleep(nanoseconds: 800_000_000)
                confirm = DoneTarget(event: sync, kind: .undo)
            }
            #endif
        }
    }
}
