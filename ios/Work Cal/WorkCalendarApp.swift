import SwiftUI
import WidgetKit

@main
struct WorkCalendarApp: App {
    @Environment(\.scenePhase) private var scenePhase

    init() {
        // Move notes and settings from older versions into the App Group the widgets read.
        SharedStore.migrateIfNeeded()
        // Save a copy for the widgets straight away, in case they can only read the keychain.
        SharedStore.publishAndReload()
    }

    var body: some Scene {
        WindowGroup {
            ContentView()
        }
        .onChange(of: scenePhase) { _, phase in
            if phase == .background {
                SharedStore.publishAndReload()
            }
        }
    }
}
