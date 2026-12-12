import SwiftUI
import WidgetKit

@main
struct WorkCalendarApp: App {
    @Environment(\.scenePhase) private var scenePhase

    init() {
        // Move notes and settings from older versions into the App Group the widgets read.
        SharedStore.migrateIfNeeded()
    }

    var body: some Scene {
        WindowGroup {
            ContentView()
        }
        .onChange(of: scenePhase) { _, phase in
            if phase == .background {
                WidgetCenter.shared.reloadAllTimelines()
            }
        }
    }
}
