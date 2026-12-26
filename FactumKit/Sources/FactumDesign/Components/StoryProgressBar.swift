#if os(iOS) || os(watchOS)
import SwiftUI

/// The thin story line at the top of a recap. Fills from the leading edge, so it runs the other
/// way in right-to-left languages.
public struct StoryProgressBar: View {
    private let count: Int
    private let index: Int
    private let progress: Double
    private let accessibilityText: String?

    /// - Parameters:
    ///   - index: The card on screen.
    ///   - progress: 0...1 through that card.
    ///   - accessibilityText: Localized position such as "2 of 5". Hidden from VoiceOver when nil.
    public init(count: Int, index: Int, progress: Double, accessibilityText: String? = nil) {
        self.count = count
        self.index = index
        self.progress = progress
        self.accessibilityText = accessibilityText
    }

    public var body: some View {
        HStack(spacing: Metrics.storyBarGap) {
            ForEach(0..<max(count, 0), id: \.self) { segment in
                SegmentShape(fraction: fill(for: segment))
                    .fill(Color.factumTextPrimary)
                    .background(Color(TokenColor.segmentIdle))
                    .clipShape(.rect(cornerRadius: Metrics.storyBarCornerRadius))
                    .frame(height: Metrics.storyBarHeight)
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text(verbatim: accessibilityText ?? ""))
        .accessibilityHidden(accessibilityText == nil)
    }

    private func fill(for segment: Int) -> Double {
        if segment < index { return 1 }
        if segment > index { return 0 }
        return min(max(progress, 0), 1)
    }
}

/// Fills from the leading edge. SwiftUI mirrors shapes in right-to-left layouts.
private struct SegmentShape: Shape {
    var fraction: Double

    var animatableData: Double {
        get { fraction }
        set { fraction = newValue }
    }

    func path(in rect: CGRect) -> Path {
        Path(CGRect(x: rect.minX, y: rect.minY, width: rect.width * CGFloat(fraction), height: rect.height))
    }
}

#Preview("Story bar") {
    VStack(spacing: 20) {
        StoryProgressBar(count: 5, index: 1, progress: 0.6)
        StoryProgressBar(count: 5, index: 1, progress: 0.6).environment(\.layoutDirection, .rightToLeft)
    }
    .padding(Metrics.storyBarInset)
    .background(Color.factumInk)
}
#endif
