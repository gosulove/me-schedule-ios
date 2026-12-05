import SwiftUI
import SwiftData

@main
struct MyPlanApp: App {
    private let container: ModelContainer
    @State private var appState = AppState()

    init() {
        var useSample = false
        #if DEBUG
        useSample = AppClock.fixedNow != nil
        #endif
        do {
            container = try ModelContainer(
                for: Tag.self, Event.self,
                configurations: ModelConfiguration(isStoredInMemoryOnly: useSample)
            )
        } catch {
            fatalError("Could not open the local store: \(error)")
        }
        NotificationScheduler.install()
        let context = container.mainContext
        #if DEBUG
        if useSample {
            SampleData.load(into: context)
            return
        }
        #endif
        Migration.run(context)
        Seed.ensureDefaultTags(context)
    }

    var body: some Scene {
        WindowGroup {
            RootView()
            .environment(appState)
            .preferredColorScheme(.light)
        }
        .modelContainer(container)
    }
}
