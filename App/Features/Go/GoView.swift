import FactumCore
import FactumDesign
import SwiftUI

/// The way out of a full screen run, back to the other tabs.
struct GoMinimize: Equatable {
    var action: @MainActor @Sendable () -> Void

    @MainActor
    func callAsFunction() { action() }

    /// The root view always asks for the same thing, so a new closure is not a new value and the
    /// screens that read it are not redrawn for it.
    static func == (lhs: GoMinimize, rhs: GoMinimize) -> Bool { true }
}

extension EnvironmentValues {
    /// Set by the root view to "show Today". While it is set, the live run takes over the tab bar and
    /// offers this as the way out. Without it the tab bar stays, so the person is never stuck.
    @Entry var goMinimize: GoMinimize? = nil
}

/// A hit being celebrated on screen. Timed by the wall clock, so it lasts about four seconds even
/// when a simulated run plays faster than real time.
struct GoCelebration: Hashable {
    var featID: String
    /// The number of hits, so the same feat in another run is a new celebration.
    var ordinal: Int
}

/// The Go tab: the start screen, the live run and the finish.
struct GoView: View {
    @Environment(AppModel.self) private var model
    @Environment(\.goMinimize) private var minimize
    @State private var celebration: GoCelebration?
    /// Goes up on start, on every hit and on end.
    @State private var hapticCount = 0

    private enum Screen: Hashable { case start, live, finish }

    private var screen: Screen {
        if model.run.finished != nil { return .finish }
        // `.ended` stays on the live screen while the workout is being saved.
        guard let phase = model.run.state?.phase, phase != .ready else { return .start }
        return .live
    }

    var body: some View {
        ZStack {
            Color.factumInk.ignoresSafeArea()
            switch screen {
            case .start:
                GoStartView()
                    .transition(.opacity)
            case .live:
                if let state = model.run.state {
                    GoLiveView(state: state, celebration: celebration)
                        .transition(.opacity)
                }
            case .finish:
                if let record = model.run.finished {
                    GoFinishView(record: record)
                        .id(record.id)
                        .transition(.opacity)
                }
            }
        }
        .animation(.easeInOut(duration: Motion.itemDuration), value: screen)
        .toolbarVisibility(screen == .live && minimize != nil ? .hidden : .automatic, for: .tabBar)
        .factumHaptic(.firm, trigger: hapticCount)
        .onChange(of: model.run.isActive) {
            hapticCount += 1
            celebration = nil
            if model.run.isActive { FactumSound.start.play() }
        }
        // Only for a run that is kept: not for a discarded one or a Start followed by End.
        .onChange(of: model.run.finished?.id) {
            guard let record = model.run.finished, record.metres >= 10 || !record.hits.isEmpty else { return }
            FactumSound.finish.play()
        }
        .onChange(of: model.run.state?.hits.count ?? 0) { old, new in
            if new > old { celebrate() }
        }
        .onChange(of: GoLogic.isSoClose(remaining: model.run.state?.remainingMetres)) { _, soClose in
            guard soClose, model.run.isActive else { return }
            // The spoken countdown says it itself.
            if !(model.settings.spokenCountdownEnabled && model.isAllowed(.spokenCountdown)) { FactumSound.soon.play() }
            announceCountdown()
        }
        .task(id: celebration) {
            guard celebration != nil else { return }
            try? await Task.sleep(for: .seconds(RunRules.hitDisplaySeconds))
            guard !Task.isCancelled else { return }
            withAnimation(.easeInOut(duration: Motion.itemDuration)) { celebration = nil }
        }
    }

    private func celebrate() {
        guard model.run.isActive, let state = model.run.state, let hit = state.hits.last,
            GoLogic.isFresh(hit, elapsed: state.elapsed)
        else { return }
        withAnimation(.easeInOut(duration: Motion.itemDuration)) {
            celebration = GoCelebration(featID: hit.featID, ordinal: state.hits.count)
        }
        hapticCount += 1
        FactumSound.hit.play()
        AccessibilityNotification.Announcement(
            GoText.hit(hit.featID, activity: state.activity, wheelchair: model.usesWheelchair)
        ).post()
    }

    /// For VoiceOver. With spoken countdowns on, the model already says it aloud.
    private func announceCountdown() {
        guard model.run.isActive, !(model.settings.spokenCountdownEnabled && model.isAllowed(.spokenCountdown)),
            let state = model.run.state, let next = state.next, let remaining = state.remainingMetres
        else { return }
        let distance = FactumFormat.countdown(remaining, units: model.settings.units, spoken: true)
        AccessibilityNotification.Announcement(L10n.string("system.spoken.countdown", distance, GoText.name(next.featID)))
            .post()
    }
}
