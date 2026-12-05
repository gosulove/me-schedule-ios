import SwiftUI
import SwiftData

/// Events that have ended, most recent first (design 10).
struct PastView: View {
    @Environment(AppState.self) private var app
    @Environment(\.dismiss) private var dismiss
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
                                    topLine: Fmt.listLine(event),
                                    bottomLine: DateLogic.pastText(event, now: now),
                                    tags: event.resolvedTags(in: tags),
                                    note: event.notes,
                                    onOpen: { app.openEdit(event) }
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
    }
}
