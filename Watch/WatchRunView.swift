import FactumContent
import FactumCore
import FactumDesign
import FactumRun
import SwiftUI

/// The live run: the numbers, and the controls one swipe to the side, as in Workout.
struct WatchRunView: View {
    let state: RunState
    @State private var page = 1

    // Written out: Xcode 27's @State macro stops the compiler synthesizing this one.
    init(state: RunState) {
        self.state = state
    }

    var body: some View {
        TabView(selection: $page) {
            WatchRunControls(state: state) { page = 1 }
                .tag(0)
            WatchRunMetrics(state: state)
                .tag(1)
        }
        .tabViewStyle(.page)
    }
}

/// Cruising, so close, or the hit.
struct WatchRunMetrics: View {
    let state: RunState
    @Environment(AppModel.self) private var model

    var body: some View {
        // Stacked, so the old state fades out over the new one without pushing it about.
        ZStack(alignment: .bottomLeading) {
            VStack(alignment: .leading, spacing: 5) {
                Spacer(minLength: 0)
                switch state.display {
                case .cruising:
                    cruising
                case .soClose(let featID, let remaining):
                    soClose(featID, remaining: remaining)
                case .hit(let featID):
                    hit(featID)
                }
            }
            .id(displayKind)
            .transition(.opacity)
        }
        .animation(Motion.smooth, value: displayKind)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .bottomLeading)
        .padding(.horizontal, 4)
        .containerBackground(for: .tabView) { backdrop }
    }

    // MARK: States

    /// Which of the three is showing, whatever its numbers.
    private var displayKind: Int {
        switch state.display {
        case .cruising: 0
        case .soClose: 1
        case .hit: 2
        }
    }

    @ViewBuilder
    private var cruising: some View {
        if let warning {
            Text(warning)
                .font(.caption2)
                .foregroundStyle(Color.factumTextDetail)
                .lineLimit(2)
        }
        HeroNumber(distance(state.metres), spec: .heroLive.sized(52))
        if let next = state.next, let remaining = state.remainingMetres {
            Text(L10n.string("watch.run.next", name(next.featID), distance(remaining)))
                .font(.footnote.weight(.semibold))
                .foregroundStyle(Color.factumTextDetail)
                .lineLimit(2)
                .minimumScaleFactor(0.8)
        }
        progressOrPaused
        figures(showsDistance: false)
    }

    @ViewBuilder
    private func soClose(_ featID: String, remaining: Double) -> some View {
        let units = model.settings.units
        let featName = name(featID)
        VStack(alignment: .leading, spacing: 2) {
            HeroNumber(
                FactumFormat.countdown(remaining, units: units), spec: .heroLive.sized(58), countsDown: true)
            LimeHeadline(L10n.string("watch.run.to", featName), highlight: featName, spec: .goalLine.sized(17))
                .lineLimit(2)
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(
            Text(
                L10n.string(
                    "watch.run.countdownA11y", FactumFormat.countdown(remaining, units: units, spoken: true), featName)))
        progressOrPaused
        figures(showsDistance: true)
    }

    @ViewBuilder
    private func hit(_ featID: String) -> some View {
        let featName = name(featID)
        LimeHeadline(hitSentence(featName), highlight: featName, spec: .cardHeadline.sized(22))
            .lineLimit(5)
        if let next = state.next, let remaining = state.remainingMetres {
            DetailText(L10n.string("watch.run.next", name(next.featID), distance(remaining)), size: 13)
                .lineLimit(2)
        }
    }

    private func hitSentence(_ name: String) -> String {
        if model.usesWheelchair { return L10n.string("watch.run.hit.wheelchair", name) }
        return switch state.activity {
        case .run: L10n.string("watch.run.hit.run", name)
        case .walk: L10n.string("watch.run.hit.walk", name)
        }
    }

    // MARK: Pieces

    @ViewBuilder
    private var progressOrPaused: some View {
        if state.phase == .paused {
            Text(L10n.string("watch.run.paused"))
                .font(.headline)
                .foregroundStyle(Color.factumTextPrimary)
        } else if state.next != nil {
            WatchProgressLine(progress: state.progressToNext)
        }
    }

    /// Time and pace, and the distance when the big number is the countdown.
    private func figures(showsDistance: Bool) -> some View {
        HStack(spacing: 4) {
            if showsDistance {
                Text(distance(state.metres))
                Spacer(minLength: 0)
            }
            Text(FactumFormat.duration(state.elapsed))
            Spacer(minLength: 0)
            if let pace {
                Text(pace)
            }
        }
        .font(.footnote.weight(.semibold))
        .monospacedDigit()
        .lineLimit(1)
        .minimumScaleFactor(0.7)
    }

    private var pace: String? {
        let units = model.settings.units
        guard let value = FactumFormat.pace(secondsPerKilometre: state.secondsPerKilometre, units: units)
        else { return nil }
        return FactumFormat.usesMiles(units)
            ? L10n.string("watch.run.paceMi", value) : L10n.string("watch.run.paceKm", value)
    }

    /// The one thing that is not as it should be.
    private var warning: String? {
        if !state.usesGPS { return L10n.string("watch.run.noGPS") }
        if model.run.isPreciseLocationOff { return L10n.string("watch.run.precise") }
        if !model.run.isWorkoutRecording { return L10n.string("watch.run.notRecording") }
        return nil
    }

    private func distance(_ metres: Double) -> String {
        FactumFormat.distance(metres, units: model.settings.units)
    }

    private func name(_ featID: String) -> String { L10n.string(FeatKeys.name(featID)) }

    // MARK: Photo

    @ViewBuilder
    private var backdrop: some View {
        switch state.display {
        case .cruising:
            WatchBackdrop(photo: model.photo(role: "go"))
        case .soClose(let featID, let remaining):
            ZStack {
                WatchBackdrop(photo: model.photo(role: "go"))
                // The next landmark starts to show through the dark.
                if let photo = featPhoto(featID) {
                    WatchBackdrop(photo: photo)
                        .opacity(0.65 * WatchFigures.closeness(remainingMetres: remaining))
                }
            }
        case .hit(let featID):
            WatchHitBackdrop(photo: featPhoto(featID))
                .id(featID)
        }
    }

    private func featPhoto(_ featID: String) -> PhotoManifest.Photo? {
        model.catalog.feat(id: featID)?.photoID.flatMap { model.photos?.photo($0) }
    }
}

/// The photo lights up on a hit.
struct WatchHitBackdrop: View {
    let photo: PhotoManifest.Photo?
    @State private var light = 0.25

    init(photo: PhotoManifest.Photo?) {
        self.photo = photo
    }

    var body: some View {
        WatchBackdrop(photo: photo, reveal: light)
            .onAppear {
                withAnimation(.easeOut(duration: 0.9)) { light = 1 }
            }
    }
}

/// Pause or resume, and hold to end.
struct WatchRunControls: View {
    let state: RunState
    var showMetrics: () -> Void
    @Environment(AppModel.self) private var model

    var body: some View {
        ScrollView {
            VStack(spacing: 10) {
                // White, so lime keeps meaning one thing during a run: the next feat.
                Button {
                    Task {
                        if state.phase == .paused {
                            await model.run.resume()
                        } else {
                            await model.run.pause()
                        }
                        showMetrics()
                    }
                } label: {
                    Text(state.phase == .paused ? L10n.string("watch.run.resume") : L10n.string("watch.run.pause"))
                        .font(.headline)
                        .foregroundStyle(Color.factumInk)
                        .frame(maxWidth: .infinity)
                }
                .buttonStyle(.borderedProminent)
                .tint(.white)
                WatchHoldButton(
                    title: L10n.string("watch.run.holdToEnd"), accessibilityTitle: L10n.string("watch.run.end")
                ) {
                    Task { await model.run.end() }
                }
                HStack {
                    Text(FactumFormat.distance(state.metres, units: model.settings.units))
                    Spacer(minLength: 0)
                    Text(FactumFormat.duration(state.elapsed))
                }
                .font(.footnote.weight(.semibold))
                .monospacedDigit()
            }
        }
    }
}

/// Held for a second, so a sleeve cannot end a run. VoiceOver activates it directly.
struct WatchHoldButton: View {
    let title: String
    let accessibilityTitle: String
    let action: () -> Void
    @State private var isPressing = false

    private let holdSeconds = 1.0

    init(title: String, accessibilityTitle: String, action: @escaping () -> Void) {
        self.title = title
        self.accessibilityTitle = accessibilityTitle
        self.action = action
    }

    var body: some View {
        Text(title)
            .font(.headline)
            .multilineTextAlignment(.center)
            .padding(.horizontal, 8)
            .frame(maxWidth: .infinity, minHeight: 48)
            .background(alignment: .leading) {
                GeometryReader { proxy in
                    Color.white.opacity(0.3)
                        .frame(width: isPressing ? proxy.size.width : 0)
                }
            }
            .clipShape(.capsule)
            .factumGlass(in: Capsule())
            .contentShape(.capsule)
            .onLongPressGesture(minimumDuration: holdSeconds) {
                action()
            } onPressingChanged: { pressing in
                withAnimation(pressing ? .linear(duration: holdSeconds) : .easeOut(duration: 0.2)) {
                    isPressing = pressing
                }
            }
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(Text(accessibilityTitle))
            .accessibilityAddTraits(.isButton)
            .accessibilityAction { action() }
    }
}
