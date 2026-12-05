import Foundation

/// "Now" for the whole app. Debug builds launched with -UseSampleData use a fixed time.
enum AppClock {
    static let fixedNow: Date? = {
        #if DEBUG
        if CommandLine.arguments.contains("-UseSampleData") { return SampleData.now }
        #endif
        return nil
    }()

    static func now() -> Date { fixedNow ?? Date() }
}
