import FactumCore
import FactumDesign
import SwiftUI

/// The glass controls of a run: distance, time and pace with Pause; Resume and Hold to end while
/// paused. Pause is white, so lime keeps meaning one thing: the next feat.
struct GoLiveBar: View {
    let state: RunState
    let units: UnitsPreference
    let pause: () -> Void
    let resume: () -> Void
    let end: () -> Void

    @Namespace private var glass
    @FactumEffects private var effects

    // Written out: with Xcode 27's @State macro the memberwise initializer may not be synthesized.
    init(
        state: RunState, units: UnitsPreference, pause: @escaping () -> Void, resume: @escaping () -> Void,
        end: @escaping () -> Void
    ) {
        self.state = state
        self.units = units
        self.pause = pause
        self.resume = resume
        self.end = end
    }

    var body: some View {
        GlassEffectContainer(spacing: 10) {
            switch state.phase {
            case .paused:
                pausedBar
            case .running:
                runningBar
            default:
                savingBar
            }
        }
        // Controls grow with Dynamic Type only so far; the numbers above are what gets read.
        .dynamicTypeSize(...DynamicTypeSize.accessibility1)
        .animation(effects.movesContent ? Motion.smooth : Motion.reduced, value: state.phase)
    }

    private var runningBar: some View {
        ViewThatFits(in: .horizontal) {
            HStack(spacing: 8) {
                distance
                Spacer(minLength: 4)
                time
                Spacer(minLength: 4)
                pace
                Spacer(minLength: 4)
                pauseButton
            }
            VStack(spacing: 8) {
                HStack {
                    distance
                    Spacer(minLength: 4)
                    time
                    Spacer(minLength: 4)
                    pace
                }
                .padding(.trailing, 18)
                pauseButton
            }
            .padding(.vertical, 8)
        }
        .padding(.leading, 24)
        .padding(.trailing, 6)
        .frame(maxWidth: .infinity, minHeight: Metrics.liveBarHeight)
        .factumGlass(
            in: RoundedRectangle(cornerRadius: Metrics.liveBarCornerRadius, style: .continuous), interactive: false
        )
        .glassEffectID("bar", in: glass)
    }

    private var pausedBar: some View {
        HStack(spacing: 10) {
            Button(action: resume) {
                whiteCapsule(L10n.string("go.resume"))
            }
            .buttonStyle(FactumPressStyle())
            GoHoldToEndButton(isWalk: state.activity == .walk, action: end)
        }
        .padding(6)
        .frame(maxWidth: .infinity, minHeight: Metrics.liveBarHeight)
        .factumGlass(
            in: RoundedRectangle(cornerRadius: Metrics.liveBarCornerRadius, style: .continuous), interactive: false
        )
        .glassEffectID("bar", in: glass)
    }

    private var savingBar: some View {
        HStack(spacing: 10) {
            FactumLoader()
                .foregroundStyle(Color.factumTextPrimary)
            Text(L10n.string("go.saving"))
                .font(.callout.weight(.semibold))
                .foregroundStyle(Color.factumTextPrimary)
        }
        .frame(maxWidth: .infinity, minHeight: Metrics.liveBarHeight)
        .factumGlass(
            in: RoundedRectangle(cornerRadius: Metrics.liveBarCornerRadius, style: .continuous), interactive: false
        )
        .glassEffectID("bar", in: glass)
    }

    private var distance: some View {
        stat(FactumFormat.distance(state.metres, units: units), label: "go.bar.distance")
    }

    private var time: some View {
        stat(FactumFormat.duration(state.elapsed), label: "go.bar.time")
    }

    private var pace: some View {
        let value = FactumFormat.pace(secondsPerKilometre: state.secondsPerKilometre, units: units)
        let text = value.map {
            L10n.string(FactumFormat.usesMiles(units) ? "go.pace.mile" : "go.pace.km", $0)
        }
        return stat(text ?? L10n.string("go.pace.none"), label: "go.bar.pace")
    }

    private func stat(_ value: String, label: String) -> some View {
        Text(value)
            .font(.callout.weight(.semibold))
            .monospacedDigit()
            // These change every second, so with Reduce Motion they just change.
            .contentTransition(effects.movesContent ? .numericText() : .identity)
            .animation(effects.movesContent ? Motion.snappy : nil, value: value)
            .foregroundStyle(Color.factumTextPrimary)
            .lineLimit(1)
            .fixedSize()
            .accessibilityLabel(Text(L10n.string(label)))
            .accessibilityValue(Text(value))
            .accessibilityShowsLargeContentViewer()
    }

    private var pauseButton: some View {
        Button(action: pause) {
            whiteCapsule(L10n.string("go.pause"))
        }
        .buttonStyle(FactumPressStyle())
        .accessibilityIdentifier("go.pause")
    }

    private func whiteCapsule(_ title: String) -> some View {
        Text(title)
            .font(.title3.weight(.heavy))
            .foregroundStyle(Color.factumTextOnLime)
            .lineLimit(1)
            .minimumScaleFactor(0.7)
            .padding(.horizontal, 16)
            .frame(minWidth: 88, minHeight: 52)
            .background(Color.white, in: .capsule)
            .contentShape(.capsule)
    }
}

/// Ending a run takes a deliberate press, so a pocket or a wet finger cannot do it.
struct GoHoldToEndButton: View {
    let isWalk: Bool
    let action: () -> Void

    @State private var isPressing = false
    @State private var confirms = false

    private static let holdSeconds = 1.2

    // Written out: with Xcode 27's @State macro the memberwise initializer may not be synthesized.
    init(isWalk: Bool, action: @escaping () -> Void) {
        self.isWalk = isWalk
        self.action = action
    }

    var body: some View {
        Text(L10n.string("go.end.hold"))
            .font(.title3.weight(.heavy))
            .foregroundStyle(Color.factumTextPrimary)
            .lineLimit(1)
            .minimumScaleFactor(0.6)
            .padding(.horizontal, 16)
            .frame(maxWidth: .infinity, minHeight: 52)
            // Fills while the finger stays down.
            .background(alignment: .leading) {
                GeometryReader { proxy in
                    Rectangle()
                        .fill(Color.white.opacity(0.32))
                        .frame(width: isPressing ? proxy.size.width : 0)
                }
            }
            .background(Color.white.opacity(0.14))
            .clipShape(.capsule)
            .contentShape(.capsule)
            .onLongPressGesture(minimumDuration: Self.holdSeconds, maximumDistance: 60) {
                action()
            } onPressingChanged: { pressing in
                withAnimation(pressing ? .linear(duration: Self.holdSeconds) : .easeOut(duration: 0.2)) {
                    isPressing = pressing
                }
            }
            .factumPressHaptic(isPressing)
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(Text(L10n.string(isWalk ? "go.end.label.walk" : "go.end.label.run")))
            .accessibilityAddTraits(.isButton)
            // VoiceOver cannot see the fill, so its double tap asks first.
            .accessibilityAction { confirms = true }
            .accessibilityIdentifier("go.end")
            .confirmationDialog(
                Text(L10n.string(isWalk ? "go.end.confirm.walk" : "go.end.confirm.run")), isPresented: $confirms,
                titleVisibility: .visible
            ) {
                Button(L10n.string("go.end.confirm.action"), action: action)
                Button(L10n.string("go.discard.keep"), role: .cancel) {}
            }
    }
}

/// The thin lime line towards the next feat. Fills from the leading edge.
struct GoProgressLine: View {
    let fraction: Double
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        GeometryReader { proxy in
            ZStack(alignment: .leading) {
                Capsule()
                    .fill(Color(TokenColor.trackDim))
                Capsule()
                    .fill(Color.factumLime)
                    .frame(width: proxy.size.width * min(max(fraction, 0), 1))
            }
        }
        .frame(height: 6)
        .animation(reduceMotion ? nil : .linear(duration: 1), value: fraction)
        // The fill animates only its length: without this it also glides after a track that moved.
        .geometryGroup()
        .accessibilityHidden(true)
    }
}
