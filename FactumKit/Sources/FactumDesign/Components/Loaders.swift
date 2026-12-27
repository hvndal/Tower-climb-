#if os(iOS) || os(watchOS)
import SwiftUI

/// Three pulsing bars in the foreground colour, wherever a spinner would go. Reduce Motion and Low
/// Power Mode: the bars keep their height and only fade.
public struct FactumLoader: View {
    private let height: CGFloat
    @FactumEffects private var effects

    public init(height: CGFloat = 16) {
        self.height = height
    }

    public var body: some View {
        let still = effects.isExport || MotionUnderTest.isOn
        let grows = effects.animatesDrawings
        TimelineView(.animation(minimumInterval: 1.0 / 30, paused: still)) { timeline in
            let time = timeline.date.timeIntervalSinceReferenceDate
            HStack(spacing: height * 0.2) {
                ForEach(0..<3, id: \.self) { index in
                    let level = still ? 1 : LoaderPulse.level(bar: grows ? index : 0, at: time)
                    Capsule()
                        .frame(width: height * 0.22, height: height)
                        .scaleEffect(y: grows ? 0.4 + 0.6 * level : 1)
                        .opacity(0.35 + 0.65 * level)
                }
            }
        }
        .frame(width: height * 1.06, height: height)
        // VoiceOver hears the system's own "in progress", as it did for the spinner.
        .accessibilityRepresentation { ProgressView() }
    }
}

/// The mark, traced in lime lines while something is being read and then crossfaded to the artwork,
/// in a loop. A quick load shows the artwork alone. Reduce Motion and Low Power Mode: the artwork,
/// breathing. It takes the artwork's proportions within the frame it is given.
public struct FactumLogoLoader: View {
    @State private var started = Date.now
    @FactumEffects private var effects

    public init() {}

    public var body: some View {
        let still = effects.isExport || MotionUnderTest.isOn
        let draws = effects.animatesDrawings
        TimelineView(.animation(minimumInterval: draws ? nil : 1.0 / 30, paused: still)) { timeline in
            let elapsed = still ? 0 : timeline.date.timeIntervalSince(started)
            let opacity: (logo: Double, lines: Double) =
                draws ? LogoTrace.opacities(at: elapsed) : (LogoTrace.pulse(at: elapsed), 0)
            ZStack {
                // The artwork itself: the runner is never redrawn. Under the trace, it stays as a ghost.
                FactumLogo(.markOnDark, decorative: true).opacity(opacity.logo)
                if draws {
                    LogoTraceLines(elapsed: elapsed).opacity(opacity.lines)
                }
            }
        }
        .aspectRatio(LogoTrace.viewBox.width / LogoTrace.viewBox.height, contentMode: .fit)
        .accessibilityRepresentation { ProgressView() }
    }
}

/// The four outlines, back to front. Each first clears what is behind it, so the shadows' hidden
/// edges stay hidden, as in the artwork.
private struct LogoTraceLines: View {
    let elapsed: Double

    var body: some View {
        GeometryReader { proxy in
            let line = StrokeStyle(
                lineWidth: max(0.75, proxy.size.width * 0.01), lineCap: .round, lineJoin: .round)
            ZStack {
                ForEach(LogoTrace.Layer.allCases, id: \.self) { layer in
                    LogoTraceShape(layer: layer)
                        .fill(Color.black)
                        .blendMode(.destinationOut)
                    LogoTraceShape(layer: layer)
                        .trim(from: 0, to: LogoTrace.drawn(layer, at: elapsed))
                        .stroke(Color.factumLime.opacity(layer.opacity), style: line)
                }
            }
            .compositingGroup()
        }
    }
}

/// One outline of the mark, fitted into its rectangle as the artwork is.
private struct LogoTraceShape: Shape {
    let layer: LogoTrace.Layer

    func path(in rect: CGRect) -> Path {
        let fit = LogoTrace.fit(in: rect)
        let transform = CGAffineTransform(a: fit.scale, b: 0, c: 0, d: fit.scale, tx: fit.offset.x, ty: fit.offset.y)
        return LogoTraceOutlines.all[layer, default: Path()].applying(transform)
    }
}

/// Read once, in viewBox coordinates.
private enum LogoTraceOutlines {
    static let all: [LogoTrace.Layer: Path] = Dictionary(
        uniqueKeysWithValues: LogoTrace.Layer.allCases.map { layer in (layer, outline(of: layer.data)) })

    private static func outline(of data: String) -> Path {
        var path = Path()
        for segment in LogoTrace.segments(data) {
            switch segment {
            case .move(let point): path.move(to: point)
            case .line(let point): path.addLine(to: point)
            case .curve(let point, let control1, let control2):
                path.addCurve(to: point, control1: control1, control2: control2)
            case .close: path.closeSubpath()
            }
        }
        return path
    }
}

/// The screen while the app is reading what it stored: the mark, traced if the read takes a moment.
public struct FactumLoadingView: View {
    public init() {}

    public var body: some View {
        ZStack {
            Color.factumInk.ignoresSafeArea()
            FactumLogoLoader()
                .frame(width: 68, height: 68)
        }
        .accessibilityElement()
        .accessibilityLabel(Text(verbatim: "Factum"))
        .accessibilityAddTraits(.updatesFrequently)
    }
}

#Preview("Loaders") {
    VStack(spacing: 32) {
        FactumLogoLoader().frame(width: 204)
        FactumLoader(height: 24).foregroundStyle(Color.factumLime)
    }
    .frame(maxWidth: .infinity, maxHeight: .infinity)
    .background(Color.factumInk)
}
#endif
