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
    /// Bumped when a notification is tapped; RootView returns to Home.
    var homeRequest = 0

    func select(_ date: Date) {
        selectedDate = DateLogic.startOfDay(date)
    }

    /// New event on `day`, or today when nil (from Home).
    func openNew(on day: Date? = nil) {
        editor = EditorTarget(
            event: nil,
            draft: .new(on: day ?? AppClock.now(), now: AppClock.now())
        )
    }

    func goHome() {
        editor = nil
        homeRequest += 1
    }

    func openEdit(_ event: Event) {
        editor = EditorTarget(event: event, draft: EventDraft(event))
    }
}
