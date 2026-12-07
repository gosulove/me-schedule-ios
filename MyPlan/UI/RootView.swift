import SwiftUI
import SwiftData

enum Route: Hashable {
    case month
    case settings
    case past
}

extension View {
    /// Bottom confirmation card (design 07): title, message, red confirm button, separate Cancel.
    func confirmSheet(isPresented: Binding<Bool>, title: String, message: String,
                      confirmTitle: String, onConfirm: @escaping () -> Void) -> some View {
        overlay {
            ZStack(alignment: .bottom) {
                if isPresented.wrappedValue {
                    Color.black.opacity(0.4)
                        .ignoresSafeArea()
                        .onTapGesture { isPresented.wrappedValue = false }
                        .transition(.opacity)
                    VStack(spacing: 10) {
                        VStack(spacing: 0) {
                            VStack(spacing: 5) {
                                Text(title).font(.system(size: 17, weight: .heavy))
                                Text(message)
                                    .font(.system(size: 14))
                                    .foregroundStyle(Tokens.Color.textSecondary)
                                    .multilineTextAlignment(.center)
                            }
                            .padding(.horizontal, 20)
                            .padding(.top, 18)
                            .padding(.bottom, 14)
                            Tokens.Color.divider.frame(height: 1)
                            Button {
                                onConfirm()
                                isPresented.wrappedValue = false
                            } label: {
                                Text(confirmTitle)
                                    .font(.system(size: 18, weight: .bold))
                                    .foregroundStyle(Tokens.Color.destructive)
                                    .frame(maxWidth: .infinity)
                                    .frame(height: 56)
                                    .contentShape(Rectangle())
                            }
                            .buttonStyle(.plain)
                        }
                        .background(Tokens.Color.surface, in: RoundedRectangle(cornerRadius: 24, style: .continuous))
                        Button { isPresented.wrappedValue = false } label: {
                            Text("Cancel")
                                .font(.system(size: 18, weight: .bold))
                                .foregroundStyle(Tokens.Color.textPrimary)
                                .frame(maxWidth: .infinity)
                                .frame(height: 56)
                                .background(Tokens.Color.surface, in: RoundedRectangle(cornerRadius: 24, style: .continuous))
                        }
                        .buttonStyle(.plain)
                    }
                    .padding(.horizontal, 10)
                    .padding(.bottom, 10)
                    .transition(.move(edge: .bottom))
                    .accessibilityAddTraits(.isModal)
                }
            }
            .animation(.easeOut(duration: 0.2), value: isPresented.wrappedValue)
        }
    }

    /// Confirmation for deleting an event (design 07).
    func deleteConfirmation(for event: Binding<Event?>, onDelete: @escaping (Event) -> Void) -> some View {
        confirmSheet(
            isPresented: Binding(
                get: { event.wrappedValue != nil },
                set: { if !$0 { event.wrappedValue = nil } }
            ),
            title: "Delete this event?",
            message: "\(event.wrappedValue?.title ?? "") and its reminder will be removed.",
            confirmTitle: "Delete Event"
        ) {
            if let e = event.wrappedValue {
                event.wrappedValue = nil
                onDelete(e)
            }
        }
    }
}

struct RootView: View {
    @Environment(AppState.self) private var app
    @Environment(\.modelContext) private var context
    @Environment(\.scenePhase) private var scenePhase
    @State private var path: [Route] = []

    var body: some View {
        @Bindable var app = app
        NavigationStack(path: $path) {
            HomeView(onMonth: { path.append(.month) },
                     onSettings: { path.append(.settings) },
                     onPast: { path.append(.past) })
                .navigationDestination(for: Route.self) { route in
                    switch route {
                    case .month: MonthView()
                    case .settings: SettingsView()
                    case .past: PastView()
                    }
                }
        }
        .sheet(item: $app.editor) { target in
            EventFormView(target: target)
                .presentationBackground(Tokens.Color.background)
                .presentationCornerRadius(Tokens.Radius.sheet)
        }
        .onChange(of: scenePhase) { _, phase in
            if phase == .active { NotificationScheduler.sync(context) }
        }
        .onChange(of: app.homeRequest) { _, _ in path = [] }
        .task {
            // Tapping a notification: close open pages and show Home.
            NotificationDelegate.shared.onOpen = {
                app.goHome()
                NotificationScheduler.sync(context)   // tapping a notification tops up the Urgent reminders
            }
            NotificationScheduler.sync(context)
            #if DEBUG
            showDebugScreen()
            #endif
        }
    }

    #if DEBUG
    /// Debug builds only: `-ShowScreen month|month-busy|month-empty|urgent-several|new-urgent|past|new|pick-date|pick-time|same-time|anytime-form|done-confirm|undo-confirm|edit|delete|settings|tag` opens that screen on launch (CI screenshots).
    private func showDebugScreen() {
        let args = CommandLine.arguments
        guard let i = args.firstIndex(of: "-ShowScreen"), i + 1 < args.count else { return }
        let anytime = (try? context.fetch(FetchDescriptor<Event>()))?.first { $0.title == "Renew Passport" }
        let lunch = (try? context.fetch(FetchDescriptor<Event>()))?.first { $0.title == "Lunch with Client" }
        switch args[i + 1] {
        case "month": path = [.month]
        case "month-busy":
            SampleData.addBusyDay(to: context)
            path = [.month]
        case "month-empty":
            app.select(DateLogic.addDays(1, to: AppClock.now()))
            path = [.month]
        case "past", "undo-confirm":
            // Design 10: Dentist Visit shows as done (it stays upcoming on Home in design 01).
            if let dentist = (try? context.fetch(FetchDescriptor<Event>()))?.first(where: { $0.title == "Dentist Visit" }) {
                DoneService.markDone(dentist, now: AppClock.now(), in: context)
            }
            path = [.past]
        case "same-time": SampleData.addSameTimeEvents(to: context)
        case "urgent-several": SampleData.addUrgentEvents(to: context)
        case "new-urgent": app.editor = EditorTarget(event: nil, draft: SampleData.newUrgentDraft(in: context))
        case "anytime-form": if let anytime { app.openEdit(anytime) }
        case "settings", "tag": path = [.settings]
        case "new", "pick-date", "pick-time": app.openNew()
        case "edit": if let lunch { app.openEdit(lunch) }
        case "delete": if let lunch { app.openEdit(lunch) }
        default: break
        }
    }
    #endif
}
