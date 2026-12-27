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
                    ? .easeOut(duration: Motion.itemDuration).delay(Motion.delay(forItem: index))
                    : .linear(duration: Motion.reducedFade)
                withAnimation(animation) { shown = true }
            }
    }
}

/// A quiet placeholder in the final layout, so nothing shifts when content arrives.
private struct SkeletonEffect: ViewModifier {
    let isLoading: Bool
    @State private var dimmed = false
    @FactumEffects private var effects

    init(isLoading: Bool) {
        self.isLoading = isLoading
    }

    func body(content: Content) -> some View {
        if isLoading {
            content
                .redacted(reason: .placeholder)
                .animation(dimmed ? .easeInOut(duration: 1.4).repeatForever(autoreverses: true) : nil) {
                    $0.opacity(dimmed ? 0.35 : 0.6)
                }
                .allowsHitTesting(false)
                .accessibilityHidden(true)
                .onAppear { dimmed = effects.animatesDrawings }
        } else {
            content
        }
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

/// The two haptics of the app.
public enum FactumHaptic: Sendable {
    /// When the light hits or a headline lands.
    case soft
    /// Start, End, and a reached target.
    case firm

    var feedback: SensoryFeedback {
        switch self {
        case .soft: .impact(flexibility: .soft, intensity: 0.7)
        case .firm: .impact(flexibility: .rigid, intensity: 1)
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
