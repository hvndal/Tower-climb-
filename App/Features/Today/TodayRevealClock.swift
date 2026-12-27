import FactumDesign
import Observation
import SwiftUI

/// How one frame of the reveal looks.
struct TodayRevealFrame: Equatable {
    var phase: TodayRevealPhase
    /// 0...1 of the lap rings.
    var drawn: Double
    /// 0...1 of the reveal light on the photo.
    var lit: Double
    /// The comparison headline is on screen.
    var landed: Bool
    var flash: Double

    static let start = TodayRevealFrame(phase: .number, drawn: 0, lit: 0, landed: false, flash: 0)
    static let rest = TodayRevealFrame(phase: .rest, drawn: 1, lit: 1, landed: true, flash: 0)
}

/// Runs the reveal: it advances by itself (unless the person asked to tap through) and on a tap.
/// Shared by Today and the first reveal in onboarding.
@MainActor @Observable
final class TodayRevealClock {
    struct Plan {
        /// Which reveal this is, so the same one is not started twice.
        var key: String
        var hasComparison: Bool
        /// The target was passed: a clean flash and the success haptic instead of the settling one.
        var reached: Bool
        /// False at accessibility text sizes, where only a tap moves on.
        var automatic: Bool
        /// False with Reduce Motion or Low Power Mode: finished drawings and short fades.
        var animates: Bool
    }

    private(set) var frame = TodayRevealFrame.rest
    private(set) var key: String?
    /// Change these to play the haptic of a reveal that came to rest short, or reached its target.
    private(set) var settles = 0
    private(set) var successes = 0

    @ObservationIgnored private var plan: Plan?
    @ObservationIgnored private var task: Task<Void, Never>?
    @ObservationIgnored private var onFinished: (@MainActor () -> Void)?

    var isPlaying: Bool { frame.phase != .rest }

    func play(_ plan: Plan, onFinished: @escaping @MainActor () -> Void) {
        task?.cancel()
        self.plan = plan
        self.onFinished = onFinished
        key = plan.key
        frame = .start
        after(TodayRevealPhase.numberDuration)
    }

    /// A tap, or the clock.
    func advance() {
        guard let plan, isPlaying else { return }
        task?.cancel()
        switch frame.phase.next(hasComparison: plan.hasComparison) {
        case .comparison: light(plan)
        case .number, .rest: finish()
        }
    }

    /// Straight to rest, without a reveal: VoiceOver, or the screen going away. `silently` for the
    /// latter, where there is nothing to feel.
    func finish(silently: Bool = false) {
        task?.cancel()
        guard isPlaying else { return }
        if !frame.landed, !silently { settles += 1 }
        withAnimation(plan?.animates == false ? Motion.reduced : Motion.smooth) {
            frame = .rest
        }
        let finished = onFinished
        onFinished = nil
        finished?()
    }

    private func light(_ plan: Plan) {
        if plan.animates {
            withAnimation(Motion.smooth) { frame.phase = .comparison }
            withAnimation(.easeOut(duration: Motion.revealDuration)) { frame.lit = 1 }
            withAnimation(.timingCurve(0.12, 0.72, 0.18, 1, duration: TodayRevealPhase.raceDuration)) { frame.drawn = 1 }
        } else {
            withAnimation(Motion.reduced) {
                frame.phase = .comparison
                frame.lit = 1
                frame.drawn = 1
            }
        }
        let landing = plan.animates ? TodayRevealPhase.raceDuration + TodayRevealPhase.hold : Motion.reducedFade
        task = Task { [weak self] in
            guard (try? await Task.sleep(for: .seconds(landing))) != nil else { return }
            self?.land(plan)
        }
    }

    private func land(_ plan: Plan) {
        withAnimation(plan.animates ? Motion.smooth : Motion.reduced) { frame.landed = true }
        if plan.reached {
            successes += 1
            if plan.animates {
                withAnimation(.easeOut(duration: 0.12)) { frame.flash = 1 }
                withAnimation(.easeIn(duration: 0.5).delay(0.12)) { frame.flash = 0 }
            }
        } else {
            settles += 1
        }
        after(TodayRevealPhase.landedDuration)
    }

    private func after(_ seconds: Double) {
        guard plan?.automatic == true else { return }
        task = Task { [weak self] in
            guard (try? await Task.sleep(for: .seconds(seconds))) != nil else { return }
            self?.advance()
        }
    }
}
