import SwiftUI
import SwiftData

enum Route: Hashable {
    case month
}

extension View {
    /// Bottom confirmation for deleting an event (design 07).
    func deleteConfirmation(for event: Binding<Event?>, onDelete: @escaping (Event) -> Void) -> some View {
        confirmationDialog(
            "Delete this event?",
            isPresented: Binding(
                get: { event.wrappedValue != nil },
                set: { if !$0 { event.wrappedValue = nil } }
            ),
            titleVisibility: .visible,
            presenting: event.wrappedValue
        ) { e in
            Button("Delete Event", role: .destructive) {
                event.wrappedValue = nil
                onDelete(e)
            }
            Button("Cancel", role: .cancel) {}
        } message: { e in
            Text("\(e.title) and its reminder will be removed.")
        }
    }
}

struct RootView: View {
    @Environment(AppState.self) private var app
    @Environment(\.modelContext) private var context
    @State private var path: [Route] = []

    var body: some View {
        @Bindable var app = app
        NavigationStack(path: $path) {
            HomeView(onMonth: { path.append(.month) }, onSettings: {})
                .navigationDestination(for: Route.self) { route in
                    switch route {
                    case .month: MonthView()
                    }
                }
        }
        .sheet(item: $app.editor) { target in
            EventFormView(target: target)
                .presentationBackground(Tokens.Color.background)
                .presentationCornerRadius(Tokens.Radius.sheet)
        }
        .deleteConfirmation(for: $app.deleteTarget) { event in
            EventService.delete(event, in: context)
        }
        .task {
            #if DEBUG
            showDebugScreen()
            #endif
        }
    }

    #if DEBUG
    /// Debug builds only: `-ShowScreen month|month-empty|new|edit|delete` opens that screen on launch (CI screenshots).
    private func showDebugScreen() {
        let args = CommandLine.arguments
        guard let i = args.firstIndex(of: "-ShowScreen"), i + 1 < args.count else { return }
        let lunch = (try? context.fetch(FetchDescriptor<Event>()))?.first { $0.title == "Lunch with Client" }
        switch args[i + 1] {
        case "month": path = [.month]
        case "month-empty":
            app.select(DateLogic.addDays(1, to: AppClock.now()))
            path = [.month]
        case "new": app.openNew()
        case "edit": if let lunch { app.openEdit(lunch) }
        case "delete": if let lunch { app.requestDelete(lunch) }
        default: break
        }
    }
    #endif
}
