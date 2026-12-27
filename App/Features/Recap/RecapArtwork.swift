// The drawings behind and above the words. FactumDesign draws the shared shapes; only the lines
// that sit on one particular photo are here. Photos are never mirrored.

import FactumContent
import FactumCore
import FactumDesign
import SwiftUI

/// The full screen layer of one card.
struct RecapBackdropView: View {
    let kind: RecapBackdropKind
    /// 0...1 of the drawing.
    let drawn: Double
    let flash: Double
    /// Top of the words, so a line never runs into them.
    let textTop: CGFloat
    /// Bottom of the header and buttons.
    let chromeBottom: CGFloat

    var body: some View {
        switch kind {
        case .gradient:
            FactumGradientBackdrop()
        case .photo(let photo, let fade):
            PhotoBackdrop(
                image: Image(uiImage: photo.image), imageSize: photo.size, focalPoint: photo.info.focalPoint,
                fade: fade, drifts: true)
        case .rings(let photo, let geometry, let laps):
            ZStack {
                LandmarkLapsView(
                    image: Image(uiImage: photo.image), geometry: geometry, laps: laps, progress: drawn, flash: flash)
                InkFade(BackdropFade(topShade: 0.2, clearUntil: 0.54, solidFrom: 0.72))
            }
            .factumGrain()
            .ignoresSafeArea()
        case .along(let photo, let points, let occluder, let crossings):
            RecapAlongView(photo: photo, points: points, occluder: occluder, crossings: crossings, progress: drawn)
                .brightness(flash * 0.3)
        case .tip(let photo, let points, let reached, let label):
            RecapTipView(photo: photo, points: points, reached: reached, label: label, progress: drawn)
                .brightness(flash * 0.3)
        case .rising(let photo, let ground, let top, let ratio, let label):
            ZStack {
                PhotoBackdrop(
                    image: Image(uiImage: photo.image), imageSize: photo.size, focalPoint: photo.info.focalPoint)
                GeometryReader { proxy in
                    let line = risingFrame(
                        photo: photo, container: proxy.size, ground: ground, top: top, ratio: ratio)
                    RisingLineView(fraction: drawn, label: label)
                        .frame(width: proxy.size.width, height: line.height)
                        .offset(y: line.minY)
                }
                .ignoresSafeArea()
            }
            .brightness(flash * 0.3)
        case .horizon(let photo, let point):
            RecapHorizonView(photo: photo, point: point, anchorY: textTop - 96)
        }
    }

    /// The frame `RisingLineView` fills: its line runs from 4 points above the bottom to 16 points
    /// below the top. A reached height ends clear above the tip.
    private func risingFrame(
        photo: RecapPhoto, container: CGSize, ground: Double, top: Double, ratio: Double
    ) -> CGRect {
        let frame = PhotoLayout.aspectFill(
            image: photo.size, container: container, focalPoint: photo.info.focalPoint,
            anchor: CGPoint(x: 0.5, y: 0.36))
        let foot = min(frame.minY + CGFloat(ground) * frame.height, textTop - 12)
        let tip = frame.minY + CGFloat(top) * frame.height
        let height = max(foot - tip, 80) * CGFloat(ratio >= 1 ? max(ratio, 1.06) : ratio)
        let head = max(foot - height, chromeBottom + 16)
        return CGRect(x: 0, y: head - 16, width: container.width, height: max(foot - head, 40) + 20)
    }
}

/// A lime line with the same halo as the other drawings.
private func strokeRecapLine(_ path: Path, width: CGFloat, in context: inout GraphicsContext) {
    for (extra, alpha) in [(12.0, 0.07), (7.0, 0.12), (3.0, 0.2), (0.0, 1.0)] {
        context.stroke(
            path, with: .color(Color.factumLime.opacity(alpha)),
            style: StrokeStyle(lineWidth: width + CGFloat(extra), lineCap: .round, lineJoin: .round))
    }
}

/// "Across" on the thing itself: the light runs its length and returns for every extra crossing.
private struct RecapAlongView: View, Animatable {
    let photo: RecapPhoto
    let points: [[Double]]
    let occluder: [[Double]]
    let crossings: Double
    var progress: Double

    nonisolated var animatableData: Double {
        get { progress }
        set { progress = newValue }
    }

    var body: some View {
        GeometryReader { proxy in
            let frame = PhotoLayout.banded(
                image: photo.size, container: proxy.size, widthFactor: 1.35,
                imageAnchor: CGPoint(x: 0.5, y: 0.74), containerAnchor: CGPoint(x: 0.5, y: 0.48))
            ZStack(alignment: .topLeading) {
                LandmarkPhotoBand(image: Image(uiImage: photo.image), frame: frame, container: proxy.size)
                Canvas { context, size in
                    func path(_ pairs: [[Double]], lift: CGFloat, closed: Bool) -> Path {
                        var path = Path()
                        for (index, pair) in pairs.enumerated() where pair.count == 2 {
                            var point = PhotoLayout.point(CGPoint(x: pair[0], y: pair[1]), in: frame)
                            point.y -= lift
                            if index == 0 { path.move(to: point) } else { path.addLine(to: point) }
                        }
                        if closed { path.closeSubpath() }
                        return path
                    }
                    if !occluder.isEmpty {
                        context.clip(to: path(occluder, lift: 0, closed: true), options: .inverse)
                    }
                    // Each crossing is one pass, a little above the one before.
                    let total = min(max(crossings, 0), 5) * min(max(progress, 0), 1)
                    let passes = Int((total - 1e-9).rounded(.up))
                    for pass in 0..<max(passes, 0) {
                        let share = min(1, total - Double(pass))
                        let forward = pass % 2 == 0
                        let line = path(forward ? points : points.reversed(), lift: CGFloat(pass) * 9, closed: false)
                        strokeRecapLine(line.trimmedPath(from: 0, to: share), width: 4, in: &context)
                    }
                }
                .factumGlow(radius: 8)
                InkFade(.card)
            }
        }
        .environment(\.layoutDirection, .leftToRight)
        .factumGrain()
        .ignoresSafeArea()
        .accessibilityHidden(true)
    }
}

/// A tower framed with its tip in view, and the person's level line above it.
private struct RecapTipView: View, Animatable {
    let photo: RecapPhoto
    let points: [[Double]]
    let reached: Bool
    let label: String
    var progress: Double

    nonisolated var animatableData: Double {
        get { progress }
        set { progress = newValue }
    }

    var body: some View {
        GeometryReader { proxy in
            let tip = points[0].count == 2 ? points[0][1] : 0.05
            let centre = (points[0][0] + points[1][0]) / 2
            // Where the tip sits on the screen, under the header.
            let tipY = proxy.size.height * 150 / 852
            let width = proxy.size.width * 2.67
            let height = width * photo.size.height / max(photo.size.width, 1)
            let x = proxy.size.width * 0.45 - CGFloat(centre) * width
            let y = tipY - CGFloat(tip) * height
            // The line rises to its place: just above the tip once reached.
            let top = tipY - (reached ? 28 : 0)
            let lineY = proxy.size.height * 0.55 + (top - proxy.size.height * 0.55) * CGFloat(min(max(progress, 0), 1))
            let start = x + CGFloat(points[0][0]) * width
            let end = min(x + CGFloat(points[1][0]) * width, proxy.size.width - 120)
            ZStack(alignment: .topLeading) {
                Color.factumInk
                Image(uiImage: photo.image)
                    .resizable()
                    .frame(width: width, height: height)
                    .mask {
                        LinearGradient(
                            stops: [
                                .init(color: .clear, location: 0), .init(color: .black, location: 0.04),
                                .init(color: .black, location: 0.7), .init(color: .clear, location: 1),
                            ],
                            startPoint: .top, endPoint: .bottom)
                    }
                    .factumFilmGrade()
                    .offset(x: x, y: y)
                InkFade(.card)
                Canvas { context, _ in
                    var line = Path()
                    line.move(to: CGPoint(x: start, y: lineY))
                    line.addLine(to: CGPoint(x: max(end, start + 60), y: lineY))
                    strokeRecapLine(line, width: 3.5, in: &context)
                    let text = context.resolve(Text(label).font(.subheadline.weight(.heavy)).foregroundStyle(Color.white))
                    context.draw(text, at: CGPoint(x: max(end, start + 60) + 10, y: lineY), anchor: .leading)
                }
                .factumGlow(radius: 8)
            }
            .frame(width: proxy.size.width, height: proxy.size.height, alignment: .topLeading)
            .clipped()
        }
        .environment(\.layoutDirection, .leftToRight)
        .factumGrain()
        .ignoresSafeArea()
        .accessibilityHidden(true)
    }
}

/// The Earth seen from above, placed so its horizon is where the straight up line starts.
private struct RecapHorizonView: View {
    let photo: RecapPhoto
    let point: [Double]
    let anchorY: CGFloat

    var body: some View {
        GeometryReader { proxy in
            let frame = PhotoLayout.banded(
                image: photo.size, container: proxy.size, widthFactor: 1.93,
                imageAnchor: CGPoint(x: point.first ?? 0.5, y: point.last ?? 0.25),
                containerAnchor: CGPoint(x: 0.38, y: max(anchorY, proxy.size.height * 0.4) / max(proxy.size.height, 1)))
            ZStack(alignment: .topLeading) {
                Color.factumInk
                Image(uiImage: photo.image)
                    .resizable()
                    .frame(width: frame.width, height: frame.height)
                    .brightness(0.08)
                    .mask {
                        LinearGradient(
                            stops: [.init(color: .clear, location: 0), .init(color: .black, location: 0.12)],
                            startPoint: .top, endPoint: .bottom)
                    }
                    .offset(x: frame.minX, y: frame.minY)
                InkFade(BackdropFade(topShade: 0.1, clearUntil: 0.56, solidFrom: 0.72))
            }
            .frame(width: proxy.size.width, height: proxy.size.height, alignment: .topLeading)
            .clipped()
        }
        .environment(\.layoutDirection, .leftToRight)
        .factumGrain()
        .ignoresSafeArea()
        .accessibilityHidden(true)
    }
}

/// The drawing in the room between the header and the headline.
struct RecapFigureView: View {
    let figure: RecapFigure
    let drawn: Double
    let flash: Double

    var body: some View {
        switch figure {
        case .none:
            Color.clear
        case .rings(let laps):
            if let geometry = Self.plainRings {
                LandmarkLapsView(image: nil, geometry: geometry, laps: laps, progress: drawn, flash: flash)
            }
        case .across(let crossings, let label):
            VStack(spacing: 0) {
                Spacer(minLength: 0)
                AcrossLineView(crossings: crossings, progress: drawn, label: label)
                    .padding(.horizontal, Metrics.textMargin)
                    .padding(.bottom, 16)
            }
            .brightness(flash * 0.4)
        case .rising(let fraction, let label):
            RisingLineView(fraction: fraction * drawn, label: label)
                .padding(.bottom, 16)
                .brightness(flash * 0.4)
        case .vertical(let direction, let value, let maximum, let label, let marks):
            VerticalScaleView(
                direction: direction, value: value, maximum: maximum, label: label, marks: marks, progress: drawn
            )
            .padding(.vertical, 24)
            .brightness(flash * 0.4)
        case .loop(let fraction, let label):
            VStack(spacing: 0) {
                Spacer(minLength: 0)
                LoopLineView(fraction: fraction * drawn, label: label)
                    .padding(.horizontal, Metrics.textMargin)
                    .padding(.bottom, 16)
            }
            .brightness(flash * 0.4)
        case .cutout(let photo):
            Image(uiImage: photo.image)
                .resizable()
                .scaledToFit()
                .factumFilmGrade()
                .shadow(color: .black.opacity(0.6), radius: 14, y: 16)
                .padding(.horizontal, 18)
                .environment(\.layoutDirection, .leftToRight)
        case .hours(let values, let labels):
            VStack(spacing: 0) {
                Spacer(minLength: 0)
                HourArchesView(values: values, axisLabels: labels, progress: drawn)
                    .frame(maxHeight: 336)
                    .padding(.horizontal, Metrics.textMargin)
                    .padding(.bottom, 24)
            }
        case .days(let days):
            RecapDayBars(days: days, progress: drawn)
        }
    }

    /// Rings with no building, for places that have no photo.
    private static let plainRings: HeroGeometry? = try? HeroGeometry.decode(Data(
        """
        {"photoID":"plain","imageWidth":1000,"imageHeight":1000,
         "placement":{"widthFactor":1,"imageAnchor":[0.5,0.5],"containerAnchor":[0.5,0.55]},
         "ring":{"center":[0.5,0.5],"radiusX":0.3,"radiusY":0.09,"step":0.01},
         "occluder":[],"frontY":0.5,"frontHidden":[]}
        """.utf8))
}

/// The seven bars keep their design size and shrink as a whole on short screens.
private struct RecapDayBars: View {
    let days: [DayBarsView.Day]
    let progress: Double
    @State private var natural: CGFloat = 392

    // Written out: Xcode 27's @State macro stops the compiler synthesizing this one.
    init(days: [DayBarsView.Day], progress: Double) {
        self.days = days
        self.progress = progress
    }

    var body: some View {
        GeometryReader { proxy in
            DayBarsView(days: days, progress: progress)
                .onGeometryChange(for: CGFloat.self) { $0.size.height } action: { natural = $0 }
                .scaleEffect(min(1, proxy.size.height / max(natural, 1)), anchor: .top)
                .padding(.top, 16)
        }
    }
}
