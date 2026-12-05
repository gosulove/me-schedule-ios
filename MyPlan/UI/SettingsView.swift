import SwiftUI
import SwiftData

/// Settings and tag management (designs 08, 09).
struct SettingsView: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.modelContext) private var context
    @Query(sort: \Tag.sortOrder) private var tags: [Tag]
    @AppStorage(AppSettings.notificationsKey) private var notificationsOn = true
    @AppStorage(AppSettings.defaultReminderKey) private var defaultReminderRaw = ReminderOption.thirtyMinutes.rawValue
    @State private var tagEditor: TagEditorTarget?

    private var defaultReminder: Binding<ReminderOption> {
        Binding(
            get: { ReminderOption(rawValue: defaultReminderRaw) ?? .thirtyMinutes },
            set: { defaultReminderRaw = $0.rawValue }
        )
    }

    var body: some View {
        VStack(spacing: 0) {
            HStack {
                CircleIconButton(icon: "chevron-left", label: "Back to My Plan", size: 44) { dismiss() }
                Spacer()
            }
            .padding(.horizontal, 20)
            .padding(.top, 8)

            Text("Settings")
                .font(Tokens.Font.settingsTitle)
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.horizontal, 22)
                .padding(.top, 10)

            ScrollView {
                VStack(alignment: .leading, spacing: 0) {
                    sectionHeader("Reminders")
                    remindersCard
                    sectionHeader("Tags")
                    tagsCard
                }
                .padding(.horizontal, 20)
                .padding(.bottom, 30)
            }
            .scrollClipDisabled()
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        .background(Tokens.Color.background.ignoresSafeArea())
        .toolbar(.hidden, for: .navigationBar)
        .background(SwipeBackEnabler())
        .onChange(of: notificationsOn) { _, on in
            // Off: cancel everything. On: ask if needed and schedule future events again.
            NotificationScheduler.sync(context, requestingPermission: on)
        }
        .sheet(item: $tagEditor) { t in
            TagEditorView(target: t)
                .presentationBackground(Tokens.Color.background)
                .presentationCornerRadius(Tokens.Radius.sheet)
        }
        .task {
            #if DEBUG
            let args = CommandLine.arguments
            if let i = args.firstIndex(of: "-ShowScreen"), i + 1 < args.count, args[i + 1] == "tag" {
                tagEditor = TagEditorTarget(tag: tags.first { $0.name == "Work" })
            }
            #endif
        }
    }

    private func sectionHeader(_ title: String) -> some View {
        Text(title)
            .font(.system(size: 14, weight: .bold))
            .foregroundStyle(Tokens.Color.textSecondary)
            .padding(.horizontal, 16)
            .padding(.top, 18)
            .padding(.bottom, 8)
    }

    private var remindersCard: some View {
        VStack(spacing: 0) {
            HStack {
                Text("Notifications").font(.system(size: 17))
                Spacer()
                Toggle("Notifications", isOn: $notificationsOn)
                    .labelsHidden()
                    .tint(Tokens.Color.switchOn)
            }
            .padding(.horizontal, 20)
            .frame(height: 50)
            .overlay(alignment: .bottom) {
                Tokens.Color.divider.frame(height: 1).padding(.leading, 20)
            }
            HStack {
                Text("Default reminder").font(.system(size: 17))
                Spacer()
                Menu {
                    Picker("Default reminder", selection: defaultReminder) {
                        ForEach(ReminderOption.allCases, id: \.self) { Text($0.label).tag($0) }
                    }
                } label: {
                    Text(defaultReminder.wrappedValue.label)
                        .font(.system(size: 16))
                        .foregroundStyle(Tokens.Color.textPrimary)
                        .padding(.horizontal, 12)
                        .frame(height: 36)
                        .background(Tokens.Color.fieldFill,
                                    in: RoundedRectangle(cornerRadius: Tokens.Radius.field, style: .continuous))
                }
            }
            .padding(.horizontal, 20)
            .frame(height: 50)
        }
        .padding(.vertical, 2)
        .frame(maxWidth: .infinity)
        .cardStyle()
    }

    private var tagsCard: some View {
        VStack(spacing: 0) {
            ForEach(tags, id: \.uid) { tag in
                Button { tagEditor = TagEditorTarget(tag: tag) } label: {
                    HStack(spacing: 12) {
                        Circle().fill(Color(hexString: tag.colourHex)).frame(width: 14, height: 14)
                        Text(tag.name).font(.system(size: 17)).lineLimit(1)
                        Spacer()
                        Text("›").font(.system(size: 20)).foregroundStyle(Tokens.Aux.dimDay)
                    }
                    .foregroundStyle(Tokens.Color.textPrimary)
                    .padding(.horizontal, 20)
                    .frame(height: 48)
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Edit tag \(tag.name)")
                .overlay(alignment: .bottom) {
                    Tokens.Color.divider.frame(height: 1).padding(.leading, 20)
                }
            }
            Button { tagEditor = TagEditorTarget(tag: nil) } label: {
                Text("+ Add Tag")
                    .font(.system(size: 17, weight: .bold))
                    .foregroundStyle(Tokens.Color.link)
                    .padding(.horizontal, 20)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .frame(height: 48)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
        }
        .padding(.vertical, 2)
        .frame(maxWidth: .infinity)
        .cardStyle()
    }
}
