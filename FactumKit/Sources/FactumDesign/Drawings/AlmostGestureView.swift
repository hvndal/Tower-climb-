#if os(iOS) || os(watchOS)
import SwiftUI

/// Runs the "almost" gesture: the light races and slows to the true fraction, holds half a
/// second, then the headline lands with one light haptic. A reached target closes with one clean
/// flash and the success haptic. With Reduce Motion, Low Power Mode or export it appears finished.
public struct AlmostGestureView<Content: View>: View {
    private let gesture: AlmostGesture
    private let isActive: Bool
    private let content: (_ drawn: Double, _ landed: Bool, _ flash: Double) -> Content

    @State private var drawn: Double = 0
    @State private var landed = false
    @State private var flash: Double = 0
    @State private var settleTrigger = 0
    @State private var successTrigger = 0
    @FactumEffects private var effects

    /// - Parameters:
    ///   - isActive: false while the card is off screen; turning true replays.
    ///   - content: Builds the card. `drawn` goes into a drawing's `progress`.
    public init(
        gesture: AlmostGesture,
        isActive: Bool = true,
        @ViewBuilder content: @escaping (_ drawn: Double, _ landed: Bool, _ flash: Double) -> Content
    ) {
        self.gesture = gesture
        self.isActive = isActive
        self.content = content
    }

    public var body: some View {
        content(
            effects.animatesDrawings ? drawn : 1,
            effects.animatesDrawings ? landed : true,
            flash
        )
        .factumHaptic(.settle, trigger: settleTrigger)
        .factumHaptic(.success, trigger: successTrigger)
        .task(id: isActive) { await run() }
    }

    private func run() async {
        drawn = 0
        landed = false
        flash = 0
        guard isActive, effects.animatesDrawings else {
            if isActive { landed = true }
            return
        }
        // Lets the zero state render before animating away from it.
        await Task.yield()
        withAnimation(.timingCurve(0.12, 0.72, 0.18, 1, duration: gesture.raceDuration)) { drawn = 1 }
        do {
            try await Task.sleep(for: .seconds(gesture.landingTime))
        } catch {
            return
        }
        withAnimation(Motion.smooth) { landed = true }
        if gesture.reached {
            successTrigger += 1
            withAnimation(.easeOut(duration: 0.12)) { flash = 1 }
            withAnimation(.easeIn(duration: 0.5).delay(0.12)) { flash = 0 }
        } else {
            settleTrigger += 1
        }
    }
}
#endif
