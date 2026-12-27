#if os(iOS) || os(watchOS)
import SwiftUI

/// Fades and rises an item into place, staggered by `index`. Reduce Motion: a plain fade.
private struct AppearEffect: ViewModifier {
    let index: Int
    @State private var shown = false
    @FactumEffects private var effects

    // Written out: Xcode 27's @State macro stops the compiler synthesizing this one.
    init(index: Int) {
        self.index = index
    }

    func body(content: Content) -> some View {
        content
            .opacity(shown || effects.isExport ? 1 : 0)
            .offset(y: shown || !effects.movesContent ? 0 : Motion.itemRise)
            .onAppear {
                let animation: Animation = effects.movesContent
                    ? Motion.smooth.delay(Motion.delay(forItem: index))
                    : Motion.reduced
                withAnimation(animation) { shown = true }
            }
    }
}

/// A quiet placeholder in the final layout, so nothing shifts when content arrives. A light crosses
/// it while it waits, and the content fades in over it. Reduce Motion: it holds still.
private struct SkeletonEffect: ViewModifier {
    let isLoading: Bool

    func body(content: Content) -> some View {
        ZStack {
            if isLoading {
                content
                    .redacted(reason: .placeholder)
                    .opacity(0.5)
                    // The same shapes at full strength, seen only where the light is.
                    .overlay {
                        content
                            .redacted(reason: .placeholder)
                            .mask { FactumShimmer(peak: 1) }
                    }
                    .allowsHitTesting(false)
                    .accessibilityHidden(true)
                    .transition(.opacity)
            } else {
                content
                    .transition(.opacity)
            }
        }
        .animation(Motion.fade, value: isLoading)
    }
}

/// A plain skeleton block for content that has no placeholder text, such as a photo.
public struct SkeletonBlock: View {
    private let cornerRadius: CGFloat

    public init(cornerRadius: CGFloat = 8) {
        self.cornerRadius = cornerRadius
    }

    public var body: some View {
        RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
            .fill(Color.white.opacity(0.08))
            .overlay { FactumShimmer() }
            .clipShape(RoundedRectangle(cornerRadius: cornerRadius, style: .continuous))
            .accessibilityHidden(true)
    }
}

/// The haptics of the app, named for what happened. None for scrolling or minor links.
public enum FactumHaptic: Sendable {
    /// A run starting.
    case firm
    /// A button going down under the finger.
    case tap
    /// Another choice picked.
    case selection
    /// Something came to rest, short of its target.
    case settle
    /// What was asked for worked, needs attention, or failed.
    case success, warning, error

    var feedback: SensoryFeedback {
        switch self {
        case .firm: .impact(flexibility: .rigid, intensity: 1)
        case .tap: .impact(flexibility: .soft, intensity: 0.6)
        case .selection: .selection
        case .settle: .impact(weight: .light, intensity: 0.7)
        case .success: .success
        case .warning: .warning
        case .error: .error
        }
    }
}

extension View {
    public func factumAppear(_ index: Int = 0) -> some View { modifier(AppearEffect(index: index)) }

    public func factumSkeleton(_ isLoading: Bool) -> some View { modifier(SkeletonEffect(isLoading: isLoading)) }

    /// Plays once each time `trigger` changes.
    public func factumHaptic(_ haptic: FactumHaptic, trigger: some Equatable) -> some View {
        sensoryFeedback(haptic.feedback, trigger: trigger)
    }

    /// For a result: `choose` gets the old and new value of `trigger` and may stay silent with nil.
    public func factumHaptic<Value: Equatable>(
        trigger: Value,
        _ choose: @escaping (Value, Value) -> FactumHaptic?
    ) -> some View {
        sensoryFeedback(trigger: trigger) { old, new in choose(old, new)?.feedback }
    }
}

#Preview("Skeleton") {
    VStack(alignment: .leading, spacing: 16) {
        SkeletonBlock().frame(height: 180)
        LimeHeadline("You climbed 16 floors.").factumSkeleton(true)
        DetailText("5.2 km on foot today").factumSkeleton(true)
    }
    .padding(Metrics.textMargin)
    .background(Color.factumInk)
}
#endif
