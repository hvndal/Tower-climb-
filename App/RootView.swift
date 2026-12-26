import FactumCore
import FactumDesign
import SwiftUI

enum AppTab: Hashable {
    case today, collection, go
}

struct RootView: View {
    @Environment(AppEnvironment.self) private var environment
    @Environment(\.scenePhase) private var scenePhase
    @State private var selection: AppTab = .today

    var body: some View {
        TabView(selection: $selection) {
            Tab(L10n.string("tab.today"), systemImage: "sun.max", value: AppTab.today) {
                TodayView()
            }
            Tab(L10n.string("tab.collection"), systemImage: "square.stack", value: AppTab.collection) {
                CollectionView()
            }
            Tab(L10n.string("tab.go"), systemImage: "figure.run", value: AppTab.go) {
                GoView()
            }
        }
        .tint(.factumLime)
        .onChange(of: scenePhase, initial: true) { _, phase in
            guard phase == .active, let action = environment.shared.takePendingAction() else { return }
            selection = action == .startRun ? .go : .today
        }
    }
}
