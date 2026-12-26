import FactumCore
import SwiftUI

@main
struct FactumApp: App {
    @State private var model = AppModel(options: FactumApp.options)

    /// The app hosts the unit tests, and then runs on the example adapters: StoreKit, HealthKit and
    /// the store on disk must be untouched when a test starts, or StoreKit's test session comes too
    /// late and offers no products.
    private static var options: LaunchOptions {
        ProcessInfo.processInfo.environment["XCTestConfigurationFilePath"] == nil
            ? .current
            : LaunchOptions(arguments: ["-factum.demo"])
    }

    var body: some Scene {
        WindowGroup {
            RootView()
                .environment(model)
                // Every screen is a frame of the same dark film.
                .preferredColorScheme(.dark)
                // Share pictures left behind if the app was ended while the share sheet was up.
                .task { ShareSheetPresenter.clearLeftovers() }
        }
    }
}
