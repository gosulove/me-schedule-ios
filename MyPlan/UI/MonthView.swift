import SwiftUI
import SwiftData

/// Month calendar (designs 03, 04).
struct MonthView: View {
    @Environment(AppState.self) private var app
    @Environment(\.dismiss) private var dismiss
    @Query(sort: \Event.start) private var events: [Event]
    @Query(sort: \Tag.sortOrder) private var tags: [Tag]
    @State private var month: Date = DateLogic.startOfMonth(containing: AppClock.now())

    private let weekdays = ["Mon", "Tue", "Wed", "Thu", "Fri", "Sat", "Sun"]
    private let columns = Array(repeating: GridItem(.flexible(), spacing: 0), count: 7)

    var body: some View {
        let dayEvents = events.filter { DateLogic.occurs($0, on: app.selectedDate) }
        VStack(spacing: 0) {
            HStack {
                roundButton("chevron-left", label: "Back to My Plan") { dismiss() }
                Spacer()
                roundButton("plus", label: "New event") { app.openNew(on: app.selectedDate) }
            }
            .padding(.horizontal, 20)
            .padding(.top, 8)

            HStack {
                Text(Fmt.monthTitle.string(from: month))
                    .font(Tokens.Font.monthTitle)
                    .lineLimit(1)
                    .minimumScaleFactor(0.8)
                Spacer(minLength: 8)
                HStack(spacing: 8) {
                    roundButton("chevron-left", label: "Previous month") { shiftMonth(-1) }
                    roundButton("chevron-right", label: "Next month") { shiftMonth(1) }
                }
            }
            .padding(.horizontal, 22)
            .padding(.vertical, 12)

            calendarCard
                .padding(.horizontal, 20)

            Text(Fmt.listDate.string(from: app.selectedDate))
                .font(.system(size: 20, weight: .heavy))
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.horizontal, 22)
                .padding(.top, 20)

            // Only this list scrolls. The ScrollView clips its content (no scrollClipDisabled), so rows
            // never draw over the calendar above; a new day makes a new ScrollView, starting at the top.
            ScrollViewReader { proxy in
                ScrollView {
                    VStack(spacing: 10) {
                        if dayEvents.isEmpty {
                            NoEventsCard(onAdd: { app.openNew(on: app.selectedDate) })
                        }
                        ForEach(dayEvents, id: \.uid) { event in
                            eventRow(event)
                        }
                    }
                    .padding(.horizontal, 20)
                    .padding(.top, 10)
                    .padding(.bottom, 24)
                }
                .id(DateLogic.calendar.startOfDay(for: app.selectedDate))
                .task {
                    #if DEBUG
                    // Screenshot `month-busy`: scroll to the last row to check the calendar stays visible.
                    let args = CommandLine.arguments
                    if let i = args.firstIndex(of: "-ShowScreen"), i + 1 < args.count, args[i + 1] == "month-busy",
                       let last = dayEvents.last {
                        try? await Task.sleep(nanoseconds: 800_000_000)
                        proxy.scrollTo(last.uid, anchor: .bottom)
                    }
                    #endif
                }
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        .background(Tokens.Color.background.ignoresSafeArea())
        .toolbar(.hidden, for: .navigationBar)
        .background(SwipeBackEnabler())
        .onAppear { month = DateLogic.startOfMonth(containing: app.selectedDate) }
    }

    private func roundButton(_ icon: String, label: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            ZStack {
                Circle().stroke(Tokens.Color.outline, lineWidth: 2)
                IconImage(name: icon, size: 22)
            }
            .frame(width: 44, height: 44)
            .contentShape(Circle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(label)
    }

    private func shiftMonth(_ delta: Int) {
        month = DateLogic.calendar.date(byAdding: .month, value: delta, to: month) ?? month
    }

    private var calendarCard: some View {
        let days = DateLogic.monthGrid(containing: month)
        let monthStart = DateLogic.startOfMonth(containing: month)
        return VStack(spacing: 6) {
            HStack(spacing: 0) {
                ForEach(weekdays, id: \.self) { d in
                    Text(d).font(Tokens.Font.caption)
                        .foregroundStyle(Tokens.Color.textSecondary)
                        .frame(maxWidth: .infinity)
                }
            }
            LazyVGrid(columns: columns, spacing: 2) {
                ForEach(days, id: \.self) { day in
                    dayCell(day, inMonth: DateLogic.calendar.isDate(day, equalTo: monthStart, toGranularity: .month))
                }
            }
        }
        .padding(.horizontal, 8)
        .padding(.top, 14)
        .padding(.bottom, 10)
        .frame(maxWidth: .infinity)
        .cardStyle()
    }

    private func dayCell(_ day: Date, inMonth: Bool) -> some View {
        let selected = DateLogic.isSameDay(day, app.selectedDate)
        let hasEvents = events.contains { DateLogic.occurs($0, on: day) }
        return Button {
            app.select(day)
            month = DateLogic.startOfMonth(containing: day)
        } label: {
            VStack(spacing: 4) {
                Text(Fmt.dayNumber.string(from: day)).font(.system(size: 17, weight: .semibold))
                Circle()
                    .fill(hasEvents ? (selected ? Color.white : Tokens.Color.eventDot) : Color.clear)
                    .frame(width: 6, height: 6)
            }
            .foregroundStyle(selected ? Color.white : (inMonth ? Tokens.Color.textPrimary : Tokens.Aux.dimDay))
            .frame(width: 44, height: 52)
            .background(selected ? Tokens.Color.textPrimary : Color.clear,
                        in: RoundedRectangle(cornerRadius: Tokens.Radius.monthDay, style: .continuous))
        }
        .buttonStyle(.plain)
        .accessibilityLabel("\(Fmt.weekday.string(from: day)) \(Fmt.dayNumber.string(from: day))")
    }

    private func eventRow(_ event: Event) -> some View {
        let first = event.resolvedTags(in: tags).first
        return Button { app.openEdit(event) } label: {
            HStack(spacing: 14) {
                RoundedRectangle(cornerRadius: 3)
                    .fill(first.map { Color(hexString: $0.colourHex) } ?? Tokens.LargeIcon.noTagTint)
                    .frame(width: 6, height: 44)
                VStack(alignment: .leading, spacing: 0) {
                    Text(event.title).font(.system(size: 18, weight: .heavy)).lineLimit(1)
                    if !event.location.isEmpty {
                        Text(event.location).font(Tokens.Font.caption)
                            .foregroundStyle(Tokens.Color.textSecondary).lineLimit(1)
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                Text(Fmt.time.string(from: event.start))
                    .font(.system(size: 16, weight: .semibold))
            }
            .padding(.horizontal, 18)
            .frame(height: 76)
            .frame(maxWidth: .infinity)
            .contentShape(Rectangle())
            .cardStyle()
        }
        .buttonStyle(.plain)
    }
}
