#if os(iOS) || os(watchOS)
import SwiftUI

/// "Across": a line of light runs the length and returns for every extra crossing.
public struct AcrossLineView: View, Animatable {
    private let crossings: Double
    private var progress: Double
    private let label: String?
    @Environment(\.layoutDirection) private var layoutDirection

    /// `label` is the localized length, such as "1,000 m".
    public init(crossings: Double, progress: Double = 1, label: String? = nil) {
        self.crossings = crossings
        self.progress = progress
        self.label = label
    }

    nonisolated public var animatableData: Double {
        get { progress }
        set { progress = newValue }
    }

    public var body: some View {
        let mirrored = layoutDirection == .rightToLeft
        VStack(spacing: 14) {
            Canvas { context, size in
                let inset: CGFloat = 10
                let legs = LineMath.across(
                    crossings: crossings,
                    progress: progress,
                    width: size.width - inset * 2,
                    baseline: size.height - inset,
                    mirrored: mirrored
                )
                for (index, leg) in legs.enumerated() {
                    let start = CGPoint(x: leg.start.x + inset, y: leg.start.y)
                    let end = CGPoint(x: leg.end.x + inset, y: leg.end.y)
                    context.strokeLime(Path(polyline: [start, end]), width: 4)
                    if index == legs.count - 1 { context.fillDot(at: end, radius: 8) }
                }
            }
            .environment(\.layoutDirection, .leftToRight)
            .frame(height: 110)
            .factumGlow(radius: 8)
            if let label {
                Text(label)
                    .font(.footnote.weight(.bold))
                    .foregroundStyle(Color.factumTextSecondary)
            }
        }
        .accessibilityHidden(true)
    }
}

/// "Towards": a line along the route that stops at the true share.
public struct TowardsLineView: View, Animatable {
    private var fraction: Double
    private let startLabel: String
    private let endLabel: String
    @Environment(\.layoutDirection) private var layoutDirection

    /// Labels are localized, such as "start" and "42.2 km".
    public init(fraction: Double, startLabel: String, endLabel: String) {
        self.fraction = fraction
        self.startLabel = startLabel
        self.endLabel = endLabel
    }

    nonisolated public var animatableData: Double {
        get { fraction }
        set { fraction = newValue }
    }

    public var body: some View {
        let mirrored = layoutDirection == .rightToLeft
        VStack(spacing: 6) {
            Canvas { context, size in
                let inset: CGFloat = 8
                let y = size.height / 2
                let width = size.width - inset * 2
                context.stroke(
                    Path(polyline: [CGPoint(x: inset, y: y), CGPoint(x: inset + width, y: y)]),
                    with: .color(.factumTrack),
                    style: StrokeStyle(lineWidth: 5, lineCap: .round)
                )
                let leg = LineMath.towards(fraction: fraction, width: width, mirrored: mirrored)
                let start = CGPoint(x: inset + leg.start.x, y: y)
                let end = CGPoint(x: inset + leg.end.x, y: y)
                if fraction > 0 { context.strokeLime(Path(polyline: [start, end]), width: 5) }
                context.fillDot(at: end, radius: 8)
            }
            .environment(\.layoutDirection, .leftToRight)
            .frame(height: 28)
            HStack {
                Text(startLabel)
                Spacer()
                Text(endLabel)
            }
            .font(.footnote.weight(.semibold))
            .foregroundStyle(Color.factumTextTertiary)
        }
        .accessibilityHidden(true)
    }
}

/// "Up": a level line rises beside the photo to the person's height. Fills its frame; sits on the
/// trailing side.
public struct RisingLineView: View, Animatable {
    private var fraction: Double
    private let label: String
    @Environment(\.layoutDirection) private var layoutDirection

    /// - Parameters:
    ///   - fraction: Person's height as a share of the drawing's full height.
    ///   - label: Localized, always with "about" for climbs.
    public init(fraction: Double, label: String) {
        self.fraction = fraction
        self.label = label
    }

    nonisolated public var animatableData: Double {
        get { fraction }
        set { fraction = newValue }
    }

    public var body: some View {
        let mirrored = layoutDirection == .rightToLeft
        Canvas { context, size in
            let trailing: CGFloat = 47
            let x = mirrored ? trailing : size.width - trailing
            let inward: CGFloat = mirrored ? 1 : -1
            let bottom = size.height - 4
            let top = LineMath.height(of: fraction, maximum: 1, from: bottom, to: 16)
            var tick = bottom
            while tick > 16 {
                context.stroke(
                    Path(polyline: [CGPoint(x: x - 6, y: tick), CGPoint(x: x + 6, y: tick)]),
                    with: .color(.white.opacity(0.7)),
                    lineWidth: 1.5
                )
                tick -= 18.25
            }
            context.strokeLime(Path(polyline: [CGPoint(x: x, y: bottom), CGPoint(x: x, y: top)]), width: 4)
            context.strokeLime(Path(polyline: [CGPoint(x: x - 12, y: top), CGPoint(x: x + 12, y: top)]), width: 4)
            let text = context.resolve(
                Text(label).font(.body.weight(.heavy)).foregroundStyle(Color.white)
            )
            // Shaded, so that it reads over a pale sky.
            context.drawLayer { layer in
                layer.addFilter(.shadow(color: .black.opacity(0.8), radius: 4))
                layer.draw(text, at: CGPoint(x: x + inward * 22, y: top + 6), anchor: mirrored ? .leading : .trailing)
            }
        }
        .environment(\.layoutDirection, .leftToRight)
        .factumGlow(radius: 8)
        .accessibilityHidden(true)
    }
}

/// "Straight up" or "straight down": a vertical line from the surface with two or three quiet
/// marks passed on the way. Fills its frame.
public struct VerticalScaleView: View, Animatable {
    public enum Direction: Hashable, Sendable { case up, down }

    public struct Mark: Hashable, Sendable {
        public var value: Double
        public var label: String

        public init(value: Double, label: String) {
            self.value = value
            self.label = label
        }
    }

    private let direction: Direction
    private let value: Double
    private let maximum: Double
    private let label: String
    private let marks: [Mark]
    private var progress: Double
    @Environment(\.layoutDirection) private var layoutDirection

    public init(
        direction: Direction,
        value: Double,
        maximum: Double? = nil,
        label: String,
        marks: [Mark] = [],
        progress: Double = 1
    ) {
        self.direction = direction
        self.value = value
        self.maximum = maximum ?? value
        self.label = label
        self.marks = marks
        self.progress = progress
    }

    nonisolated public var animatableData: Double {
        get { progress }
        set { progress = newValue }
    }

    public var body: some View {
        let mirrored = layoutDirection == .rightToLeft
        Canvas { context, size in
            // Up sits left of center, down sits on the right, as in the designs.
            var x = size.width * (direction == .up ? 0.38 : 0.84)
            var side: CGFloat = direction == .up ? 1 : -1
            if mirrored {
                x = size.width - x
                side = -side
            }
            let from: CGFloat = direction == .up ? size.height - 6 : 6
            let to: CGFloat = direction == .up ? 14 : size.height - 14
            context.stroke(
                Path(polyline: [CGPoint(x: x - 60, y: from), CGPoint(x: x + 60, y: from)]),
                with: .color(.white.opacity(0.28)),
                lineWidth: 2
            )
            var labelled: [CGFloat] = []
            for mark in marks {
                let y = LineMath.height(of: mark.value, maximum: maximum, from: from, to: to)
                context.stroke(
                    Path(polyline: [CGPoint(x: x - 9, y: y), CGPoint(x: x + 9, y: y)]),
                    with: .color(.white.opacity(0.75)),
                    style: StrokeStyle(lineWidth: 2, lineCap: .round)
                )
                // Two marks close together keep both ticks and one name, so names never overprint.
                guard !labelled.contains(where: { abs($0 - y) < 20 }) else { continue }
                labelled.append(y)
                let text = context.resolve(
                    Text(mark.label).font(.footnote.weight(.semibold)).foregroundStyle(Color.factumTextTertiary)
                )
                context.draw(text, at: CGPoint(x: x + side * 20, y: y), anchor: side > 0 ? .leading : .trailing)
            }
            let end = LineMath.height(of: value * min(max(progress, 0), 1), maximum: maximum, from: from, to: to)
            context.strokeLime(Path(polyline: [CGPoint(x: x, y: from), CGPoint(x: x, y: end)]), width: 4)
            context.fillDot(at: CGPoint(x: x, y: end), radius: 8)
            let text = context.resolve(
                Text(label).font(.title3.weight(.heavy)).foregroundStyle(Color.white)
            )
            // Before the line in reading order, where there is room in both directions. Going up, the
            // marks are on the other side; going down they are all well above the line's end.
            context.drawLayer { layer in
                layer.addFilter(.shadow(color: .black.opacity(0.8), radius: 4))
                layer.draw(text, at: CGPoint(x: x + (mirrored ? 20 : -20), y: end), anchor: mirrored ? .leading : .trailing)
            }
        }
        .environment(\.layoutDirection, .leftToRight)
        .factumGlow(radius: 8)
        .accessibilityHidden(true)
    }
}

/// "Round a loop": a flat loop that stops at the true share, just before closing.
public struct LoopLineView: View, Animatable {
    private var fraction: Double
    private let label: String
    @Environment(\.layoutDirection) private var layoutDirection

    public init(fraction: Double, label: String) {
        self.fraction = fraction
        self.label = label
    }

    nonisolated public var animatableData: Double {
        get { fraction }
        set { fraction = newValue }
    }

    public var body: some View {
        let mirrored = layoutDirection == .rightToLeft
        ZStack {
            Canvas { context, size in
                let inset: CGFloat = 8
                var inner = context
                inner.translateBy(x: inset, y: inset)
                let loop = LineMath.Loop(
                    size: CGSize(width: size.width - inset * 2, height: size.height - inset * 2),
                    mirrored: mirrored
                )
                let track = Path(polyline: loop.polyline(to: 1), closed: true)
                inner.fill(track, with: .color(.factumInk.opacity(0.5)))
                inner.stroke(track, with: .color(.white.opacity(0.28)), lineWidth: 5)
                if fraction > 0 {
                    inner.strokeLime(Path(polyline: loop.polyline(to: fraction)), width: 5)
                }
                inner.fillDot(at: loop.point(at: fraction), radius: 8)
            }
            .environment(\.layoutDirection, .leftToRight)
            .factumGlow(radius: 8)
            Text(label)
                .font(.subheadline.weight(.heavy))
                .foregroundStyle(Color.white)
                .lineLimit(1)
                .minimumScaleFactor(0.6)
                .padding(.horizontal, 36)
        }
        .frame(height: 60)
        .accessibilityHidden(true)
    }
}

#Preview("Lines") {
    VStack(spacing: 24) {
        AcrossLineView(crossings: 2.4, label: "1,000 m")
        TowardsLineView(fraction: 0.91, startLabel: "start", endLabel: "42.2 km")
        LoopLineView(fraction: 0.93, label: "Yamanote Line")
        RisingLineView(fraction: 0.6, label: "about 48 m").frame(height: 220)
        VerticalScaleView(direction: .up, value: 420, label: "420 m",
                          marks: [.init(value: 120, label: "one"), .init(value: 300, label: "two")])
            .frame(height: 260)
    }
    .padding(Metrics.textMargin)
    .background(Color.factumInk)
}
#endif
