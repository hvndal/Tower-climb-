import SwiftUI

@main
struct FactumApp: App {
    @State private var model = AppModel()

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
