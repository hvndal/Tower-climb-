import ActivityKit
import FactumCore
import FactumDesign
import FactumSystem
import SwiftUI
import WidgetKit

/// Go on the Lock Screen, in the Dynamic Island and in the watch's Smart Stack: distance, time and
/// the countdown to the next feat. No route or location.
struct RunLiveActivity: Widget {
    var body: some WidgetConfiguration {
        ActivityConfiguration(for: RunActivityAttributes.self) { context in
            RunActivityView(state: context.state, isWalk: context.attributes.isWalk)
                .activityBackgroundTint(Color.factumInk)
                .activitySystemActionForegroundColor(Color.factumTextPrimary)
        } dynamicIsland: { context in
            let state = context.state
            let text = RunActivityText(state: state)
            return DynamicIsland {
                DynamicIslandExpandedRegion(.leading) {
                    Text(text.distance)
                        .font(.title2.weight(.heavy))
                        .monospacedDigit()
                        .rollingDigits()
                        .foregroundStyle(Color.factumTextPrimary)
                        .lineLimit(1)
                        .minimumScaleFactor(0.6)
                }
                DynamicIslandExpandedRegion(.trailing) {
                    RunTime(state: state)
                        .font(.title2.weight(.heavy))
                        .multilineTextAlignment(.trailing)
                }
                DynamicIslandExpandedRegion(.bottom) {
                    VStack(alignment: .leading, spacing: 8) {
                        if let line = text.line {
                            LimeHeadline(line, highlight: text.highlight, spec: .cardHeadline.sized(19))
                                .lineLimit(2)
                        }
                        RunProgress(value: text.progress)
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                }
            } compactLeading: {
                ShareTile(side: 22)
            } compactTrailing: {
                Text(text.countdown ?? text.distance)
                    .font(.body.weight(.bold))
                    .monospacedDigit()
                    .rollingDigits(countsDown: text.countdown != nil)
                    .foregroundStyle(text.countdown == nil ? Color.factumTextPrimary : Color.factumLime)
                    .lineLimit(1)
                    .minimumScaleFactor(0.6)
            } minimal: {
                if let countdown = text.countdown {
                    Text(countdown)
                        .font(.caption2.weight(.heavy))
                        .monospacedDigit()
                        .rollingDigits(countsDown: true)
                        .foregroundStyle(Color.factumLime)
                        .lineLimit(1)
                        .minimumScaleFactor(0.5)
                } else {
                    ShareTile(side: 22)
                }
            }
            .keylineTint(Color.factumLime)
        }
        // The watch's Smart Stack and CarPlay.
        .supplementalActivityFamilies([.small])
    }
}

/// Digits roll when a widget or the Live Activity gets a new number. Reduce Motion: a crossfade.
private struct RollingDigits: ViewModifier {
    let countsDown: Bool
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    func body(content: Content) -> some View {
        content.contentTransition(reduceMotion ? .opacity : .numericText(countsDown: countsDown))
    }
}

extension View {
    func rollingDigits(countsDown: Bool = false) -> some View {
        modifier(RollingDigits(countsDown: countsDown))
    }
}

extension RunActivityText {
    /// Distances in the person's units, as last published by the app.
    init(state: RunActivityAttributes.ContentState) {
        self.init(
            metres: state.metres, nextFeatID: state.nextFeatID, remainingMetres: state.remainingMetres,
            isSoClose: state.isSoClose, hitCount: state.hitCount,
            units: SharedStore().todaySummary?.units ?? .automatic)
    }
}

/// The Lock Screen banner, and the smaller layout for the watch.
private struct RunActivityView: View {
    @Environment(\.activityFamily) private var activityFamily
    let state: RunActivityAttributes.ContentState
    let isWalk: Bool

    var body: some View {
        let text = RunActivityText(state: state)
        Group {
            if activityFamily == .small {
                small(text)
            } else {
                banner(text)
            }
        }
        .environment(\.factumIsExport, true)
        // The Lock Screen banner has a fixed height, so very large text would be cut off.
        .dynamicTypeSize(...DynamicTypeSize.xxLarge)
    }

    private func banner(_ text: RunActivityText) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack(spacing: 8) {
                ShareTile(side: 24)
                title
                Spacer(minLength: 8)
                RunTime(state: state)
                    .font(.title3.weight(.heavy))
                    .multilineTextAlignment(.trailing)
            }
            Text(text.distance)
                .monospacedDigit()
                .rollingDigits()
                .factumType(.heroLive.sized(36), for: text.distance, scales: false)
                .foregroundStyle(Color.factumTextPrimary)
                .lineLimit(1)
                .minimumScaleFactor(0.6)
            if let line = text.line {
                LimeHeadline(line, highlight: text.highlight, spec: .cardHeadline.sized(18))
                    .lineLimit(2)
            }
            RunProgress(value: text.progress)
        }
        .padding(14)
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    /// One big figure (the countdown, when there is one), and the line under it.
    private func small(_ text: RunActivityText) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            HStack {
                Text(text.countdown ?? text.distance)
                    .font(.title3.weight(.heavy))
                    .monospacedDigit()
                    .rollingDigits(countsDown: text.countdown != nil)
                    .foregroundStyle(Color.factumTextPrimary)
                    .lineLimit(1)
                    .minimumScaleFactor(0.6)
                Spacer(minLength: 4)
                RunTime(state: state)
                    .font(.footnote.weight(.semibold))
                    .multilineTextAlignment(.trailing)
            }
            if let line = text.line {
                LimeHeadline(line, highlight: text.highlight, spec: .cardHeadline.sized(14))
                    .lineLimit(2)
            }
            RunProgress(value: text.progress)
        }
        .padding(10)
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private var title: some View {
        Text(L10n.string(state.pausedElapsed != nil ? "widget.live.paused" : isWalk ? "widget.live.walk" : "widget.live.run"))
            .font(.subheadline.weight(.semibold))
            .foregroundStyle(Color.factumTextSecondary)
            .lineLimit(1)
    }
}

/// Moving time. The system counts it up by itself; while paused it stands still.
private struct RunTime: View {
    let state: RunActivityAttributes.ContentState

    var body: some View {
        time
            .monospacedDigit()
            .foregroundStyle(state.pausedElapsed == nil ? Color.factumTextPrimary : Color.factumTextSecondary)
            .lineLimit(1)
    }

    private var time: Text {
        if let paused = state.pausedElapsed { return Text(FactumFormat.duration(paused)) }
        // A Live Activity lasts hours, not days.
        return Text(timerInterval: state.timerStart...state.timerStart.addingTimeInterval(86_400), countsDown: false)
    }
}

/// The thin lime line that fills towards the next feat.
private struct RunProgress: View {
    let value: Double?

    var body: some View {
        if let value {
            ProgressView(value: value)
                .progressViewStyle(.linear)
                .tint(Color.factumLime)
                .accessibilityHidden(true)
        }
    }
}
