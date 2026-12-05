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
    var selectedDate: Date = DateLogic.startOfDay(AppClock.now())
    var editor: EditorTarget?
    var deleteTarget: Event?

    func select(_ date: Date) {
        selectedDate = DateLogic.startOfDay(date)
    }

    func moveWeek(by weeks: Int) {
        selectedDate = DateLogic.addDays(7 * weeks, to: selectedDate)
    }

    func openNew() {
        editor = EditorTarget(
            event: nil,
            draft: .new(on: selectedDate, now: AppClock.now(), reminder: AppSettings.defaultReminder)
        )
    }

    func openEdit(_ event: Event) {
        editor = EditorTarget(event: event, draft: EventDraft(event))
    }

    func requestDelete(_ event: Event) {
        deleteTarget = event
    }
}
