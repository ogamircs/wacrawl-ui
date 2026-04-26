import SwiftUI

@main
struct WacrawlApp: App {
    @State private var appState = AppState()

    var body: some Scene {
        WindowGroup("Wacrawl") {
            RootView()
                .environment(appState)
                .frame(minWidth: 900, minHeight: 600)
                .task {
                    await appState.refreshStatus()
                }
        }
        .windowStyle(.titleBar)
        .commands {
            CommandGroup(replacing: .newItem) {}
        }
    }
}
