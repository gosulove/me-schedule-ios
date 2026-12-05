import SwiftUI
import SwiftData

/// New / edit event sheet (designs 05, 06).
struct EventFormView: View {
    let target: EditorTarget

    @Environment(AppState.self) private var app
    @Environment(\.dismiss) private var dismiss
    @Environment(\.modelContext) private var context
    @Query(sort: \Tag.sortOrder) private var tags: [Tag]

    @State private var draft: EventDraft
    /// Remembered when All-day is switched on, so switching it off restores a sensible time.
    @State private var timedOffset: TimeInterval
    @State private var timedDuration: TimeInterval
    @State private var deleting: Event?
    @State private var tagEditor: TagEditorTarget?

    init(target: EditorTarget) {
        self.target = target
        let d = target.draft
        _draft = State(initialValue: d)
        _timedOffset = State(initialValue: d.allDay ? 9 * 3600 : d.start.timeIntervalSince(DateLogic.startOfDay(d.start)))
        _timedDuration = State(initialValue: d.allDay ? 3600 : max(d.end.timeIntervalSince(d.start), 0))
    }

    private var isNew: Bool { target.event == nil }
    private var rowHeight: CGFloat { isNew ? 48 : 46 }
    private let hint = Color(hex: 0x68686E)

    var body: some View {
        VStack(spacing: 0) {
            topBar
            ScrollView {
                VStack(spacing: Tokens.Spacing.cardGapForm) {
                    titleCard
                    dateCard
                    tagsCard
                    detailsCard
                    if !isNew { deleteButton }
                }
                .padding(.horizontal, Tokens.Spacing.pageMargin)
                .padding(.top, 2)
                .padding(.bottom, 30)
            }
            .scrollDismissesKeyboard(.interactively)
            .scrollClipDisabled()
        }
        .background(Tokens.Color.background.ignoresSafeArea())
        .environment(\.locale, Locale(identifier: "en_GB"))
        .environment(\.calendar, DateLogic.calendar)
        .deleteConfirmation(for: $deleting) { event in
            EventService.delete(event, in: context)
            NotificationScheduler.sync(context)
            dismiss()
        }
        .sheet(item: $tagEditor) { t in
            TagEditorView(target: t) { saved in
                if !draft.tagIds.contains(saved.uid) { draft.tagIds.append(saved.uid) }
            }
            .presentationBackground(Tokens.Color.background)
            .presentationCornerRadius(Tokens.Radius.sheet)
        }
        .task {
            #if DEBUG
            let args = CommandLine.arguments
            if let i = args.firstIndex(of: "-ShowScreen"), i + 1 < args.count, args[i + 1] == "delete" {
                deleting = target.event
            }
            #endif
        }
    }

    // MARK: Top bar

    private var topBar: some View {
        ZStack {
            Text(isNew ? "New Event" : "Edit Event").font(.system(size: 18, weight: .bold))
            HStack {
                Button { dismiss() } label: {
                    Text("Cancel").font(.system(size: 17)).frame(height: 44)
                }
                .buttonStyle(.plain)
                Spacer()
                Button(action: save) {
                    Text("Save")
                        .font(.system(size: 17))
                        .foregroundStyle(.white)
                        .frame(width: 84, height: 44)
                        .background(Tokens.Color.textPrimary, in: Capsule())
                }
                .buttonStyle(.plain)
                .disabled(!draft.canSave)
                .opacity(draft.canSave ? 1 : 0.35)
            }
        }
        .padding(.horizontal, 20)
        .padding(.vertical, 14)
    }

    // MARK: Cards

    private var selectedTags: [Tag] {
        draft.tagIds.compactMap { id in tags.first { $0.uid == id } }
    }

    private var titleCard: some View {
        let first = selectedTags.first
        return HStack(spacing: 20) {
            ZStack {
                Circle().fill(first.map { Color(hexString: $0.colourHex).opacity(Tokens.LargeIcon.backdropAlpha) }
                              ?? Tokens.LargeIcon.noTagBackdrop)
                IconImage(name: first?.icon ?? "calendar", size: 30,
                          tint: first.map { Color(hexString: $0.colourHex) } ?? Tokens.LargeIcon.noTagTint)
            }
            .frame(width: 64, height: 64)
            VStack(alignment: .leading, spacing: 0) {
                Text("Title").font(.system(size: 15)).foregroundStyle(hint)
                TextField("Event title", text: $draft.title)
                    .font(.system(size: 21, weight: .heavy))
                    .submitLabel(.done)
                    .padding(.vertical, 4)
            }
        }
        .padding(.horizontal, 20)
        .padding(.vertical, 14)
        .frame(maxWidth: .infinity)
        .cardStyle()
    }

    private func row<T: View>(icon: String?, title: String, divider: Bool = true,
                              @ViewBuilder trailing: () -> T) -> some View {
        HStack(spacing: 18) {
            ZStack { if let icon { IconImage(name: icon, size: 24) } }.frame(width: 24, height: 24)
            HStack {
                Text(title).font(.system(size: 17))
                Spacer(minLength: 8)
                trailing()
            }
            .padding(.trailing, 16)
            .frame(maxHeight: .infinity)
            .overlay(alignment: .bottom) {
                if divider { Tokens.Color.divider.frame(height: 1) }
            }
        }
        .padding(.leading, 20)
        .frame(height: rowHeight)
    }

    private var startBinding: Binding<Date> {
        Binding(
            get: { draft.start },
            set: { new in
                let delta = new.timeIntervalSince(draft.start)
                draft.start = new
                draft.end = draft.end.addingTimeInterval(delta)
            }
        )
    }

    private var allDayBinding: Binding<Bool> {
        Binding(
            get: { draft.allDay },
            set: { on in
                let cal = DateLogic.calendar
                if on {
                    timedOffset = draft.start.timeIntervalSince(cal.startOfDay(for: draft.start))
                    timedDuration = max(draft.end.timeIntervalSince(draft.start), 0)
                    draft.start = cal.startOfDay(for: draft.start)
                    draft.end = max(cal.startOfDay(for: draft.end), draft.start)
                } else {
                    let day = cal.startOfDay(for: draft.start)
                    let endDay = cal.startOfDay(for: draft.end)
                    draft.start = day.addingTimeInterval(timedOffset)
                    if endDay == day {
                        draft.end = draft.start.addingTimeInterval(timedDuration)
                    } else {
                        let endOffset = (timedOffset + timedDuration).truncatingRemainder(dividingBy: 86_400)
                        draft.end = max(endDay.addingTimeInterval(endOffset), draft.start)
                    }
                }
                draft.allDay = on
            }
        )
    }

    private var dateCard: some View {
        let components: DatePickerComponents = draft.allDay ? [.date] : [.date, .hourAndMinute]
        return VStack(spacing: 0) {
            row(icon: "clock", title: "Starts") {
                DatePicker("Starts", selection: startBinding, displayedComponents: components)
                    .labelsHidden().datePickerStyle(.compact)
            }
            row(icon: "hourglass", title: "Ends") {
                DatePicker("Ends", selection: $draft.end, in: draft.start..., displayedComponents: components)
                    .labelsHidden().datePickerStyle(.compact)
            }
            row(icon: nil, title: "All-day") {
                Toggle("All-day", isOn: allDayBinding).labelsHidden().tint(Tokens.Color.switchOn)
            }
            row(icon: "bell", title: "Reminder", divider: false) {
                Menu {
                    Picker("Reminder", selection: $draft.reminder) {
                        ForEach(ReminderOption.allCases, id: \.self) { Text($0.label).tag($0) }
                    }
                } label: {
                    Text(draft.reminder.label)
                        .font(.system(size: 16))
                        .foregroundStyle(Tokens.Color.textPrimary)
                        .padding(.horizontal, 12)
                        .frame(height: 36)
                        .background(Tokens.Color.fieldFill, in: RoundedRectangle(cornerRadius: Tokens.Radius.field, style: .continuous))
                }
            }
        }
        .padding(.vertical, 4)
        .frame(maxWidth: .infinity)
        .cardStyle()
    }

    private func tagButton(_ tag: Tag) -> some View {
        let selected = draft.tagIds.contains(tag.uid)
        return Button {
            if let i = draft.tagIds.firstIndex(of: tag.uid) { draft.tagIds.remove(at: i) }
            else { draft.tagIds.append(tag.uid) }
        } label: {
            HStack(spacing: 10) {
                IconImage(name: tag.icon, size: 22, tint: selected ? .white : Tokens.Color.textPrimary)
                Text(tag.name).font(.system(size: 16, weight: .bold)).lineLimit(1)
                Spacer(minLength: 0)
                if selected { Image(systemName: "checkmark").font(.system(size: 14, weight: .bold)) }
            }
            .foregroundStyle(selected ? Color.white : Tokens.Color.textPrimary)
            .padding(.horizontal, 14)
            .frame(height: isNew ? 48 : 44)
            .background {
                if selected {
                    RoundedRectangle(cornerRadius: Tokens.Radius.tagButton, style: .continuous)
                        .fill(Tokens.gradient(forColourHex: tag.colourHex))
                } else {
                    RoundedRectangle(cornerRadius: Tokens.Radius.tagButton, style: .continuous)
                        .fill(Tokens.Color.fieldFill)
                }
            }
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(selected ? .isSelected : [])
    }

    private var tagsCard: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Text("Tags").font(.system(size: 17))
                Spacer()
                if !isNew {
                    Button { tagEditor = TagEditorTarget(tag: nil) } label: {
                        Text("+ New Tag").font(.system(size: 15, weight: .bold))
                            .foregroundStyle(Tokens.Color.link).frame(height: 44)
                    }
                    .buttonStyle(.plain)
                }
            }
            .frame(height: 28)
            LazyVGrid(columns: [GridItem(.flexible(), spacing: 10), GridItem(.flexible())], spacing: 10) {
                ForEach(tags, id: \.uid) { tagButton($0) }
            }
            if isNew {
                Button { tagEditor = TagEditorTarget(tag: nil) } label: {
                    Text("+ New Tag")
                        .font(.system(size: 16, weight: .bold))
                        .foregroundStyle(Tokens.Color.link)
                        .frame(maxWidth: .infinity)
                        .frame(height: 44)
                        .overlay(
                            RoundedRectangle(cornerRadius: Tokens.Radius.tagButton, style: .continuous)
                                .strokeBorder(Color(hex: 0xB4B4BC), style: StrokeStyle(lineWidth: 2, dash: [6, 4]))
                        )
                }
                .buttonStyle(.plain)
            }
        }
        .padding(.horizontal, 20)
        .padding(.top, 12)
        .padding(.bottom, 14)
        .frame(maxWidth: .infinity)
        .cardStyle()
    }

    private var detailsCard: some View {
        VStack(spacing: 0) {
            HStack(spacing: 18) {
                IconImage(name: "pin", size: 24).frame(width: 24)
                HStack {
                    Text("Location").font(.system(size: 17))
                    TextField("Optional", text: $draft.location)
                        .font(.system(size: 16))
                        .multilineTextAlignment(.trailing)
                }
                .padding(.trailing, 16)
                .frame(maxHeight: .infinity)
                .overlay(alignment: .bottom) { Tokens.Color.divider.frame(height: 1) }
            }
            .padding(.leading, 20)
            .frame(height: rowHeight)
            HStack(alignment: .top, spacing: 18) {
                IconImage(name: "note", size: 24).frame(width: 24).padding(.top, 2)
                VStack(alignment: .leading, spacing: 0) {
                    Text("Notes").font(.system(size: 17))
                    TextField("Optional", text: $draft.notes, axis: .vertical)
                        .font(.system(size: 16))
                        .lineLimit(1...6)
                        .padding(.top, 6)
                }
            }
            .padding(.top, 10)
            .padding(.leading, 20)
            .padding(.trailing, 16)
        }
        .padding(.top, 4)
        .padding(.bottom, 12)
        .frame(maxWidth: .infinity)
        .cardStyle()
    }

    private var deleteButton: some View {
        Button { deleting = target.event } label: {
            Text("Delete Event")
                .font(.system(size: 17, weight: .bold))
                .foregroundStyle(Tokens.Color.destructive)
                .frame(maxWidth: .infinity)
                .frame(height: 46)
                .cardStyle(cornerRadius: 23)
        }
        .buttonStyle(.plain)
    }

    // MARK: Actions

    private func save() {
        guard draft.canSave else { return }
        if let event = target.event {
            EventService.update(event, with: draft, in: context)
        } else {
            EventService.create(draft, in: context)
        }
        app.select(draft.start)
        // The permission prompt appears the first time an event with a reminder is saved.
        NotificationScheduler.sync(context, requestingPermission: draft.reminder != .none && AppSettings.notificationsEnabled)
        dismiss()
    }
}
