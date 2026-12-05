import SwiftUI
import Observation

@Observable
final class AppState {
    var selectedDate: Date = DateLogic.startOfDay(AppClock.now())

    func select(_ date: Date) {
        selectedDate = DateLogic.startOfDay(date)
    }

    func moveWeek(by weeks: Int) {
        selectedDate = DateLogic.addDays(7 * weeks, to: selectedDate)
    }
}
