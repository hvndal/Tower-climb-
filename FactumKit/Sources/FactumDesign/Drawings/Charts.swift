#if os(iOS) || os(watchOS)
import SwiftUI

/// "By hour": 24 columns of Colosseum arches. Time runs from the leading edge.
public struct HourArchesView: View, Animatable {
    private let values: [Double]
    private let axisLabels: [Int: String]
    private var progress: Double
    @Environment(\.layoutDirection) private var layoutDirection

    /// - Parameters:
    ///   - values: One per hour from midnight.
    ///   - axisLabels: Localized hour names by index, such as 0, 6, 12, 18.
    public init(values: [Double], axisLabels: [Int: String], progress: Double = 1) {
        self.values = values
        self.axisLabels = axisLabels
        self.progress = progress
    }

    nonisolated public var animatableData: Double {
        get { progress }
        set { progress = newValue }
    }

    public var body: some View {
        let mirrored = layoutDirection == .rightToLeft
        Canvas { context, size in
            let labelHeight: CGFloat = 26
            let chart = CGSize(width: size.width, height: max(0, size.height - labelHeight))
            let shown = min(max(progress, 0), 1)
            for column in ChartMath.arches(values: values, size: chart, mirrored: mirrored) {
                var frame = column.frame
                frame.size.height *= CGFloat(shown)
                frame.origin.y = chart.height - frame.height
                var path = Path(frame)
                for window in column.windows where window.top > frame.minY + 4 {
                    let radius = window.width / 2
                    let spring = window.bottom - window.sides
                    path.move(to: CGPoint(x: window.x - radius, y: window.bottom))
                    path.addLine(to: CGPoint(x: window.x - radius, y: spring))
                    path.addArc(center: CGPoint(x: window.x, y: spring), radius: radius,
                                startAngle: .degrees(180), endAngle: .degrees(360), clockwise: false)
                    path.addLine(to: CGPoint(x: window.x + radius, y: window.bottom))
                    path.closeSubpath()
                }
                let style = FillStyle(eoFill: true)
                if column.isPeak {
                    context.stroke(Path(frame), with: .color(.factumLime.opacity(0.14)), lineWidth: 12)
                    context.stroke(Path(frame), with: .color(.factumLime.opacity(0.24)), lineWidth: 5)
                    context.fill(path, with: .color(.factumLime), style: style)
                } else {
                    context.fill(path, with: .linearGradient(
                        Gradient(colors: [Color(TokenColor.columnTop), Color(TokenColor.columnBottom)]),
                        startPoint: CGPoint(x: frame.midX, y: frame.minY),
                        endPoint: CGPoint(x: frame.midX, y: frame.maxY)
                    ), style: style)
                }
            }
            context.fill(Path(CGRect(x: 0, y: chart.height, width: size.width, height: 1.5)),
                         with: .color(.white.opacity(0.35)))
            let slot = values.isEmpty ? 0 : size.width / CGFloat(values.count)
            for (index, label) in axisLabels {
                let leading = CGFloat(index) * slot
                let x = mirrored ? size.width - leading : leading
                let text = context.resolve(
                    Text(label).font(.caption.weight(.semibold)).foregroundStyle(Color.factumTextTertiary)
                )
                context.draw(text, at: CGPoint(x: x, y: chart.height + 14), anchor: mirrored ? .trailing : .leading)
            }
        }
        .environment(\.layoutDirection, .leftToRight)
        .accessibilityHidden(true)
    }
}

/// "By day": seven bars of light, the best one lime. Bars start at zero at the leading edge.
public struct DayBarsView: View {
    public struct Day: Hashable, Sendable {
        public var name: String
        public var valueText: String
        public var value: Double

        public init(name: String, valueText: String, value: Double) {
            self.name = name
            self.valueText = valueText
            self.value = value
        }
    }

    private let days: [Day]
    private let progress: Double
    @ScaledMetric(relativeTo: .footnote) private var barHeight: CGFloat = 19

    public init(days: [Day], progress: Double = 1) {
        self.days = days
        self.progress = progress
    }

    public var body: some View {
        GeometryReader { proxy in
            let lengths = ChartMath.dayBarLengths(values: days.map(\.value), width: proxy.size.width)
            let best = days.map(\.value).max() ?? 0
            VStack(alignment: .leading, spacing: 37) {
                ForEach(Array(days.enumerated()), id: \.offset) { index, day in
                    row(day, length: lengths[index] * CGFloat(min(max(progress, 0), 1)),
                        isBest: best > 0 && day.value == best)
                }
            }
        }
        .frame(height: CGFloat(days.count) * (barHeight + 37))
    }

    /// Leading alignment mirrors by itself, so bars grow from the right in right-to-left layouts.
    private func row(_ day: Day, length: CGFloat, isBest: Bool) -> some View {
        // The name and value sit inside the bar when it is long enough to hold them.
        let inside = length >= 130
        return ZStack(alignment: .leading) {
            Color.white.opacity(0.055)
            if length > 0 {
                Rectangle()
                    .fill(isBest ? AnyShapeStyle(Color.factumLime) : AnyShapeStyle(LinearGradient(
                        stops: [
                            .init(color: .white, location: 0),
                            .init(color: Color(TokenColor(hex: 0xCFE3E4)), location: 0.75),
                            .init(color: Color(TokenColor(hex: 0x7FA3A8, opacity: 0.55)), location: 1),
                        ],
                        startPoint: .leading,
                        endPoint: .trailing
                    )))
                    .frame(width: length)
                    .shadow(color: (isBest ? Color.factumLime : Color.white).opacity(isBest ? 0.8 : 0.3), radius: 8)
            }
            if inside {
                HStack {
                    Text(day.name)
                    Spacer(minLength: 4)
                    Text(day.valueText).monospacedDigit()
                }
                .foregroundStyle(Color.factumTextOnLime)
                .padding(.leading, Metrics.textMargin)
                .padding(.trailing, 10)
                .frame(width: length)
            } else {
                HStack(spacing: 8) {
                    Text(day.name)
                    Text(day.valueText).monospacedDigit()
                }
                .foregroundStyle(Color.factumTextPrimary)
                .padding(.leading, max(Metrics.textMargin, length + 8))
            }
        }
        .font(.footnote.weight(.heavy))
        .lineLimit(1)
        .frame(height: barHeight)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text(verbatim: "\(day.name), \(day.valueText)"))
    }
}

#Preview("Charts") {
    let hours: [Double] = [0, 0, 0, 0, 0, 0, 60, 310, 420, 120, 90, 150, 380, 210, 80, 70, 130, 440, 2000, 460, 180, 70, 30, 0]
    VStack(spacing: 32) {
        HourArchesView(values: hours, axisLabels: [0: "12 am", 6: "6 am", 12: "noon", 18: "6 pm"])
            .frame(height: 320)
            .padding(.horizontal, Metrics.textMargin)
        DayBarsView(days: [
            .init(name: "Mon", valueText: "5.2", value: 5.2),
            .init(name: "Tue", valueText: "0.3", value: 0.3),
            .init(name: "Sat", valueText: "9.6", value: 9.6),
        ])
    }
    .background(Color.factumInk)
}
#endif
