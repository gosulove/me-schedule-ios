import SwiftUI
import SwiftData

/// What a Done / Undo alert is about. The title is copied so the alert survives the event changing.
struct DoneTarget: Identifiable {
    let event: Event
    let kind: DoneKind
    let title: String
    var id: UUID { event.uid }

    init(event: Event, kind: DoneKind) {
        self.event = event
        self.kind = kind
        let t = event.title
        self.title = t.count > 60 ? String(t.prefix(60)) + "…" : t
    }
}

enum DoneActions {
    /// Applies Done or Undo and rebuilds the reminders (Done cancels them, Undo brings them back).
    static func perform(_ target: DoneTarget, in context: ModelContext) {
        switch target.kind {
        case .done: DoneService.markDone(target.event, now: AppClock.now(), in: context)
        case .undo: DoneService.undo(target.event, now: AppClock.now(), in: context)
        }
        NotificationScheduler.sync(context)
    }
}

extension View {
    /// System alert for Done (design 15) and Undo (design 16), with the event title.
    func doneAlert(_ target: Binding<DoneTarget?>, onConfirm: @escaping (DoneTarget) -> Void) -> some View {
        alert(
            target.wrappedValue?.kind == .undo ? "Undo?" : "Mark as done?",
            isPresented: Binding(get: { target.wrappedValue != nil }, set: { if !$0 { target.wrappedValue = nil } }),
            presenting: target.wrappedValue
        ) { t in
            Button("Cancel", role: .cancel) {}
            Button(t.kind == .undo ? "Undo" : "Done") { onConfirm(t) }
        } message: { t in
            Text(t.title)
        }
    }
}
