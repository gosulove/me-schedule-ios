import SwiftUI
import Observation

struct EditorTarget: Identifiable {
    let id = UUID()
    /// nil = new event.
    let event: Event?
    let draft: EventDraft
}

struct TagEditorTarget: Identifiable {
    let id = UUID()
    /// nil = new tag.
    let tag: Tag?
}

@Observable
final class AppState {
    /// Day selected in the month calendar (also where a new event from the calendar goes).
    var selectedDate: Date = DateLogic.startOfDay(AppClock.now())
    var editor: EditorTarget?

    func select(_ date: Date) {
        selectedDate = DateLogic.startOfDay(date)
    }

    /// New event on `day`, or today when nil (from Home).
    func openNew(on day: Date? = nil) {
        editor = EditorTarget(
            event: nil,
            draft: .new(on: day ?? AppClock.now(), now: AppClock.now(), reminder: AppSettings.defaultReminder)
        )
    }

    func openEdit(_ event: Event) {
        editor = EditorTarget(event: event, draft: EventDraft(event))
    }
}
