import SwiftUI

@main
struct ImmichNativeApp: App {
    @StateObject private var model = LibraryViewModel()

    var body: some Scene {
        WindowGroup("Immich") {
            ContentView()
                .environmentObject(model)
                .frame(minWidth: 980, minHeight: 640)
        }
        .commands {
            CommandGroup(after: .newItem) {
                Button("Refresh Library") { Task { await model.load() } }
                    .keyboardShortcut("r")
            }
        }
        Settings { SettingsView().environmentObject(model) }
    }
}
