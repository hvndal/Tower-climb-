import FactumContent
import FactumCore
import FactumDesign
import SwiftUI

/// The Watch app: today's two cards and Go, or the run while there is one.
struct WatchRootView: View {
    @Environment(AppModel.self) private var model
    @Environment(\.scenePhase) private var scenePhase
    @State private var page = WatchPage.number

    var body: some View {
        Group {
            if let record = model.run.finished {
                WatchSummaryView(record: record)
            } else if let state = model.run.state {
                if state.phase == .ended {
                    VStack(spacing: 8) {
                        FactumLogoLoader()
                            .frame(width: 68)
                        Text(L10n.string("watch.run.saving"))
                            .multilineTextAlignment(.center)
                    }
                    .accessibilityElement(children: .combine)
                } else {
                    WatchRunView(state: state)
                }
            } else {
                WatchTodayPages(page: $page)
            }
        }
        .onChange(of: scenePhase, initial: true) { _, phase in
            Task { await sceneChanged(to: phase) }
        }
    }

    private func sceneChanged(to phase: ScenePhase) async {
        await model.sceneChanged(active: phase == .active)
        guard phase == .active else { return }
        switch model.consumePendingAction() {
        case .startRun: page = .go
        case .showDay, .showWeek: page = .number
        case nil: break
        }
    }
}

enum WatchPage: Hashable {
    /// Card 1, or the Health connect screen.
    case number
    /// Card 2.
    case comparison
    case go
}

extension AppModel {
    /// One of the background photos a screen uses, such as "go" or "dailyNumber".
    func photo(role: String) -> PhotoManifest.Photo? {
        photos?.roles[role].flatMap { photos?.photo($0) }
    }
}
