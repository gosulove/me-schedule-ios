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
    @State private var picker: PickerKind?
    @State private var deleting: Event?
    @State private var tagEditor: TagEditorTarget?
    @State private var doneConfirm: DoneTarget?

    enum PickerKind { case date, time }

    init(target: EditorTarget) {
        self.target = target
        _draft = State(initialValue: target.draft)
    }

    private var isNew: Bool { target.event == nil }
    private var rowHeight: CGFloat { isNew ? 48 : 46 }
    private let hint = Color(hex: 0x68686E)

    var body: some View {
        VStack(spacing: 0) {
            topBar
                .background(Tokens.Color.background)
                .zIndex(1)
            ScrollView {
                VStack(spacing: Tokens.Spacing.cardGapForm) {
                    titleCard
                    dateCard
                    tagsCard
                    detailsCard
                    if !isNew { doneButton }
                    if !isNew { deleteButton }
                }
                .padding(.horizontal, Tokens.Spacing.pageMargin)
                .padding(.top, 2)
                .padding(.bottom, 30)
            }
            .scrollDismissesKeyboard(.interactively)
        }
        .background(Tokens.Color.background.ignoresSafeArea())
        .environment(\.locale, Locale(identifier: "en_GB"))
        .environment(\.calendar, DateLogic.calendar)
        .deleteConfirmation(for: $deleting) { event in
            EventService.delete(event, in: context)
            NotificationScheduler.sync(context)
            dismiss()
        }
        .doneAlert($doneConfirm) { t in
            // The edits in the form are saved first, then Done / Undo is applied.
            let wasPast = eventIsPast
            let draftTitle = draft.title.trimmingCharacters(in: .whitespacesAndNewlines)
            guard !draftTitle.isEmpty, wasPast == (t.kind == .undo) else { return }
            EventService.update(t.event, with: draft, in: context)
            DoneActions.perform(DoneTarget(event: t.event, kind: t.kind), in: context)
            dismiss()
        }
        .sheet(item: $tagEditor) { t in
            TagEditorView(target: t) { saved in
                draft.tagId = saved.uid
            }
            .presentationBackground(Tokens.Color.background)
            .presentationCornerRadius(Tokens.Radius.sheet)
        }
        .task {
            #if DEBUG
            let args = CommandLine.arguments
            if let i = args.firstIndex(of: "-ShowScreen"), i + 1 < args.count {
                switch args[i + 1] {
                case "delete": deleting = target.event
                case "pick-date": picker = .date
                case "pick-time": picker = .time
                default: break
                }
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

    private var selectedTag: Tag? { draft.tagId.flatMap { id in tags.first { $0.uid == id } } }

    private var titleCard: some View {
        let first = selectedTag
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

    private func pill(_ text: String, active: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(text)
                .font(.system(size: 16))
                .foregroundStyle(active ? Color.white : Tokens.Color.textPrimary)
                .padding(.horizontal, 12)
                .frame(height: 36)
                .background(active ? Tokens.Color.textPrimary : Tokens.Color.fieldFill,
                            in: RoundedRectangle(cornerRadius: Tokens.Radius.field, style: .continuous))
        }
        .buttonStyle(.plain)
    }

    private func menuLabel(_ text: String) -> some View {
        Text(text)
            .font(.system(size: 16))
            .foregroundStyle(Tokens.Color.textPrimary)
            .padding(.horizontal, 12)
            .frame(height: 36)
            .background(Tokens.Color.fieldFill, in: RoundedRectangle(cornerRadius: Tokens.Radius.field, style: .continuous))
    }

    private var dateCard: some View {
        // Without a date there is no reminder: the rows show None and are greyed out.
        let timed = draft.isTimed
        return VStack(spacing: 0) {
            row(icon: "clock", title: "Starts") {
                HStack(spacing: 8) {
                    pill(draft.hasDate ? Fmt.pickerDate(draft.start) : "No date", active: picker == .date) {
                        picker = picker == .date ? nil : .date
                    }
                    if draft.hasDate {
                        pill(Fmt.time.string(from: draft.start), active: picker == .time) {
                            picker = picker == .time ? nil : .time
                        }
                    }
                }
            }
            row(icon: "bell", title: "Reminder") {
                Menu {
                    Picker("Reminder", selection: $draft.reminder) {
                        ForEach(ReminderOption.allCases, id: \.self) { Text($0.label).tag($0) }
                    }
                } label: { menuLabel(timed ? draft.reminder.label : ReminderOption.none.label) }
                .disabled(!timed)
            }
            .opacity(timed ? 1 : 0.35)
            row(icon: "repeat", title: "Repeat") {
                Menu {
                    Picker("Repeat", selection: $draft.repeatCount) {
                        ForEach(1...Reminders.maxRepeat, id: \.self) { Text(Fmt.repeatLabel($0)).tag($0) }
                    }
                } label: { menuLabel(Fmt.repeatLabel(draft.repeatCount)) }
                .disabled(!timed || draft.reminder == .none)
            }
            .opacity(timed && draft.reminder != .none ? 1 : 0.35)
            urgentRow
        }
        .padding(.vertical, 4)
        .frame(maxWidth: .infinity)
        .cardStyle()
        .overlay(alignment: .topLeading) { pickerLayer }
        .zIndex(1)
    }

    /// 2.4: red Urgent switch under Repeat. Not affected by No date.
    private var urgentRow: some View {
        HStack(spacing: 18) {
            ZStack { IconImage(name: "urgent", size: 22, tint: Tokens.Color.urgent) }.frame(width: 24, height: 24)
            HStack {
                Text("Urgent").font(.system(size: 17, weight: .bold)).foregroundStyle(Tokens.Color.urgent)
                Spacer(minLength: 8)
                Toggle("Urgent", isOn: $draft.urgent)
                    .labelsHidden()
                    .tint(Tokens.Color.urgent)
            }
            .padding(.trailing, 16)
            .frame(maxHeight: .infinity)
        }
        .padding(.leading, 20)
        .frame(height: rowHeight)
        .accessibilityElement(children: .combine)
    }

    /// Dismiss layer plus the floating date / time panel (designs 11, 12).
    @ViewBuilder private var pickerLayer: some View {
        if let kind = picker {
            Group {
                switch kind {
                case .date: DatePanel(draft: $draft, onDone: { picker = nil })
                case .time: TimePanel(draft: $draft, onDone: { picker = nil })
                }
            }
            // Tapping anywhere outside the panel closes it and keeps the chosen values.
            .background {
                Color.black.opacity(0.001)
                    .padding(-2000)
                    .onTapGesture { picker = nil }
            }
            .padding(.top, 4 + rowHeight + 4)
            .transition(.opacity)
        }
    }

    private func tagButton(_ tag: Tag) -> some View {
        let selected = draft.tagId == tag.uid
        return Button {
            // One tag at most: another tag replaces it, the selected one clears it.
            draft.tagId = selected ? nil : tag.uid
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

    /// The event is in Past (finished, or its start time has come): the button is Undo, otherwise Mark as Done.
    private var eventIsPast: Bool {
        target.event.map { DateLogic.isPast($0, now: AppClock.now()) } ?? false
    }

    private var doneButton: some View {
        Button {
            if let e = target.event { doneConfirm = DoneTarget(event: e, kind: eventIsPast ? .undo : .done) }
        } label: {
            Text(eventIsPast ? "Undo" : "Mark as Done")
                .font(.system(size: 17, weight: .bold))
                .foregroundStyle(.white)
                .frame(maxWidth: .infinity)
                .frame(height: 50)
                .background(eventIsPast ? Tokens.Color.textPrimary : Color(hex: 0x2FA45A), in: Capsule())
        }
        .buttonStyle(.plain)
        .disabled(!draft.canSave)
        .opacity(draft.canSave ? 1 : 0.35)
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
        if draft.hasDate { app.select(draft.start) }
        // The permission prompt appears the first time an event with a reminder is saved.
        NotificationScheduler.sync(context, requestingPermission: draft.isTimed && draft.reminder != .none)
        dismiss()
    }
}

/// Floating card shared by both panels.
private struct PanelCard<Content: View>: View {
    @ViewBuilder var content: Content
    var body: some View {
        content
            .padding(16)
            .frame(maxWidth: .infinity)
            .background(Tokens.Color.surface, in: RoundedRectangle(cornerRadius: Tokens.Radius.card, style: .continuous))
            .shadow(color: Color(red: 40 / 255, green: 35 / 255, blue: 70 / 255).opacity(0.18), radius: 25, x: 0, y: 16)
    }
}

/// Full-width grey button at the bottom of the date panel (`No date`).
private struct PanelNoneButton: View {
    let title: String
    let action: () -> Void
    var body: some View {
        Button(action: action) {
            Text(title)
                .font(.system(size: 16, weight: .bold))
                .foregroundStyle(Tokens.Color.textPrimary)
                .frame(maxWidth: .infinity)
                .frame(height: 46)
                .background(Tokens.Color.fieldFill, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
        }
        .buttonStyle(.plain)
        .padding(.top, 12)
    }
}

/// Month calendar (design 11). Tapping a day selects it and closes the panel; `No date` clears it.
private struct DatePanel: View {
    @Binding var draft: EventDraft
    let onDone: () -> Void
    @State private var month: Date

    init(draft: Binding<EventDraft>, onDone: @escaping () -> Void) {
        _draft = draft
        self.onDone = onDone
        // Without a date the panel opens on the current month, with nothing highlighted.
        let shown = draft.wrappedValue.hasDate ? draft.wrappedValue.start : AppClock.now()
        _month = State(initialValue: DateLogic.startOfMonth(containing: shown))
    }

    private let cols = Array(repeating: GridItem(.flexible(), spacing: 0), count: 7)

    var body: some View {
        let cal = DateLogic.calendar
        let grid = DateLogic.monthGrid(containing: month)
        PanelCard {
            VStack(spacing: 0) {
                HStack {
                    Text(Fmt.monthTitle.string(from: month)).font(.system(size: 20, weight: .heavy))
                    Spacer()
                    arrow("chevron.left", label: "Previous month") { shift(-1) }
                    arrow("chevron.right", label: "Next month") { shift(1) }
                }
                LazyVGrid(columns: cols, spacing: 0) {
                    ForEach(Array(["M", "T", "W", "T", "F", "S", "S"].enumerated()), id: \.offset) { _, d in
                        Text(d).font(.system(size: 15)).foregroundStyle(Tokens.Color.textSecondary).frame(height: 30)
                    }
                    ForEach(grid, id: \.self) { day in
                        if cal.isDate(day, equalTo: month, toGranularity: .month) {
                            dayCell(day)
                        } else {
                            Color.clear.frame(height: 38)
                        }
                    }
                }
                PanelNoneButton(title: "No date") {
                    draft.hasDate = false
                    onDone()
                }
            }
        }
    }

    private func arrow(_ name: String, label: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: name).font(.system(size: 17, weight: .bold))
                .foregroundStyle(Tokens.Color.textPrimary)
                .frame(width: 44, height: 44)
        }
        .buttonStyle(.plain)
        .accessibilityLabel(label)
    }

    private func dayCell(_ day: Date) -> some View {
        let cal = DateLogic.calendar
        let isSel = draft.hasDate && cal.isDate(day, inSameDayAs: draft.start)
        return Button {
            if draft.hasDate {
                // Keeps the time.
                let t = cal.dateComponents([.hour, .minute], from: draft.start)
                draft.start = cal.date(bySettingHour: t.hour ?? 0, minute: t.minute ?? 0, second: 0, of: day) ?? day
            } else {
                // From No date: the time becomes the next whole hour (can be changed afterwards).
                draft.start = DateLogic.newEventStart(on: day, now: AppClock.now())
            }
            draft.hasDate = true
            onDone()
        } label: {
            Text(Fmt.dayNumber.string(from: day))
                .font(.system(size: 18, weight: isSel ? .bold : .regular))
                .foregroundStyle(isSel ? Color.white : Tokens.Color.textPrimary)
                .frame(maxWidth: .infinity)
                .frame(height: 38)
                .background(isSel ? Tokens.Color.textPrimary : Color.clear,
                            in: RoundedRectangle(cornerRadius: 12, style: .continuous))
        }
        .buttonStyle(.plain)
    }

    private func shift(_ n: Int) {
        month = DateLogic.calendar.date(byAdding: .month, value: n, to: month) ?? month
    }
}

/// Hour 00-23 and minute 00-55 (design 12). Hour keeps the panel open; minute closes it.
private struct TimePanel: View {
    @Binding var draft: EventDraft
    let onDone: () -> Void

    private let cols = Array(repeating: GridItem(.flexible(), spacing: 6), count: 6)

    var body: some View {
        let cal = DateLogic.calendar
        let hour = cal.component(.hour, from: draft.start)
        let minute = cal.component(.minute, from: draft.start)
        PanelCard {
            VStack(alignment: .leading, spacing: 8) {
                Text("Hour").font(.system(size: 15)).foregroundStyle(Tokens.Color.textSecondary)
                LazyVGrid(columns: cols, spacing: 6) {
                    ForEach(0..<24, id: \.self) { h in
                        cell(String(format: "%02d", h), selected: h == hour) { set(hour: h, minute: minute) }
                    }
                }
                Text("Minute").font(.system(size: 15)).foregroundStyle(Tokens.Color.textSecondary).padding(.top, 8)
                LazyVGrid(columns: cols, spacing: 6) {
                    ForEach(Array(stride(from: 0, to: 60, by: 5)), id: \.self) { m in
                        cell(String(format: ":%02d", m), selected: m == minute) {
                            set(hour: hour, minute: m)
                            onDone()
                        }
                    }
                }
            }
        }
    }

    private func cell(_ text: String, selected: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(text)
                .font(.system(size: 18, weight: selected ? .bold : .regular))
                .foregroundStyle(selected ? Color.white : Tokens.Color.textPrimary)
                .frame(maxWidth: .infinity)
                .frame(height: 40)
                .background(selected ? Tokens.Color.textPrimary : Tokens.Aux.chipFill,
                            in: RoundedRectangle(cornerRadius: 12, style: .continuous))
        }
        .buttonStyle(.plain)
    }

    private func set(hour: Int, minute: Int) {
        let cal = DateLogic.calendar
        draft.start = cal.date(bySettingHour: hour, minute: minute, second: 0, of: cal.startOfDay(for: draft.start)) ?? draft.start
    }
}
