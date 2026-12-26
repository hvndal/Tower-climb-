#if os(iOS)
@preconcurrency import ActivityKit
import FactumCore
import Foundation

/// Starts, updates and ends the Go Live Activity. The widget extension draws it from
/// `RunActivityAttributes`. No route or location goes into it.
public enum RunLiveActivityController {
    public static func contentState(for run: RunState, now: Date) -> RunActivityAttributes.ContentState {
        let next = run.next
        let remaining = run.remainingMetres
        return RunActivityAttributes.ContentState(
            metres: run.metres,
            timerStart: now.addingTimeInterval(-run.elapsed),
            pausedElapsed: run.phase == .paused ? run.elapsed : nil,
            nextFeatID: next?.featID,
            remainingMetres: remaining,
            isSoClose: remaining.map { $0 <= RunRules.soCloseMetres } ?? false,
            hitCount: run.hits.count)
    }

    public static func start(_ state: RunActivityAttributes.ContentState, isWalk: Bool) async {
        await endAll()
        guard ActivityAuthorizationInfo().areActivitiesEnabled else { return }
        _ = try? Activity.request(
            attributes: RunActivityAttributes(isWalk: isWalk), content: ActivityContent(state: state, staleDate: nil))
    }

    public static func update(_ state: RunActivityAttributes.ContentState) async {
        for activity in Activity<RunActivityAttributes>.activities {
            await activity.update(ActivityContent(state: state, staleDate: nil))
        }
    }

    public static func endAll() async {
        for activity in Activity<RunActivityAttributes>.activities {
            await activity.end(nil, dismissalPolicy: .immediate)
        }
    }
}
#endif
