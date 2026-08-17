import SwiftUI

@main
struct MLSNoteWatcherApp: App {
    var body: some Scene {
        WindowGroup {
            MainView()
        }
        .windowResizability(.contentSize)

        Settings {
            SettingsView()
        }
    }
}
