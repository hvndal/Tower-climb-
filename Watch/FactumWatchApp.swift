import SwiftUI

@main
struct FactumWatchApp: App {
    @State private var environment = AppEnvironment()

    var body: some Scene {
        WindowGroup {
            WatchRootView()
                .environment(environment)
        }
    }
}
