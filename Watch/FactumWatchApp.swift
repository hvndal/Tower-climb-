import FactumSystem
import Observation
import SwiftUI
import WatchKit

@main
struct FactumWatchApp: App {
    @State private var model = AppModel()
    @State private var haptics = WatchRunHaptics()

    var body: some Scene {
        let model = self.model
        let haptics = self.haptics
        return WindowGroup {
            WatchRootView()
                .environment(model)
                .onAppear { haptics.follow(model.run) }
        }
        // The iPhone sent new settings or today's recap while the app was not on screen. The model
        // takes them in from Watch Connectivity; this keeps the app awake long enough to do it.
        .backgroundTask(.watchConnectivity) {
            await model.start()
            try? await Task.sleep(for: .seconds(3))
        }
    }
}

/// Taps the wrist as the run changes. It follows the run itself, not a view, so a hit is felt with
/// the wrist down too (watchOS allows that during a workout session).
@MainActor
final class WatchRunHaptics {
    private var run: RunController?
    private var last: WatchRunMoment?

    func follow(_ run: RunController) {
        guard self.run == nil else { return }
        self.run = run
        observe()
    }

    private func observe() {
        guard let run else { return }
        let moment = withObservationTracking {
            run.state.map(WatchRunMoment.init)
        } onChange: { [weak self] in
            Task { @MainActor in self?.observe() }
        }
        if let cue = WatchRunMoment.cue(from: last, to: moment) {
            WKInterfaceDevice.current().play(cue.haptic)
        }
        last = moment
    }
}

extension WatchHapticCue {
    var haptic: WKHapticType {
        switch self {
        case .start, .resume: .start
        case .pause, .end: .stop
        case .countdown: .directionUp
        // The strongest tap there is.
        case .hit: .notification
        }
    }
}
