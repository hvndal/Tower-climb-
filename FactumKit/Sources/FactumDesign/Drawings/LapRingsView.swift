#if os(iOS) || os(watchOS)
import SwiftUI

/// "Around": lime rings around the real building, passing behind it and in front of it.
/// The rings keep their direction in every language and the photo is never mirrored.
public struct LandmarkLapsView: View, Animatable {
    private let image: Image?
    private let geometry: HeroGeometry
    private let laps: Double
    private var progress: Double
    private let containerAnchorY: Double?
    private let widthFactor: Double?
    private let flash: Double

    /// - Parameters:
    ///   - image: The landmark photo matching `geometry`, or nil to draw the rings alone over a
    ///     photo the caller has placed with `geometry.frame(in:)`.
    ///   - laps: The true number, such as 9.5.
    ///   - progress: 0...1 of the drawing, animatable.
    ///   - containerAnchorY: Height of the landmark in the card, for story and post formats.
    ///   - flash: 0...1 brightening when a target is reached.
    public init(
        image: Image?,
        geometry: HeroGeometry,
        laps: Double,
        progress: Double = 1,
        containerAnchorY: Double? = nil,
        widthFactor: Double? = nil,
        flash: Double = 0
    ) {
        self.image = image
        self.geometry = geometry
        self.laps = laps
        self.progress = progress
        self.containerAnchorY = containerAnchorY
        self.widthFactor = widthFactor
        self.flash = flash
    }

    nonisolated public var animatableData: Double {
        get { progress }
        set { progress = newValue }
    }

    public var body: some View {
        GeometryReader { proxy in
            let frame = geometry.frame(in: proxy.size, containerAnchorY: containerAnchorY, widthFactor: widthFactor)
            ZStack(alignment: .topLeading) {
                if let image {
                    LandmarkPhotoBand(image: image, frame: frame, container: proxy.size)
                }
                rings(frame: frame)
                    .factumGlow(radius: max(4, frame.width * 0.012))
                    .brightness(flash * 0.5)
            }
        }
        .environment(\.layoutDirection, .leftToRight)
        .accessibilityHidden(true)
    }

    private func rings(frame: CGRect) -> some View {
        // A running track is straighter than an ellipse, so its rings are squared off to lie on the lanes.
        let squareness = geometry.photoID == "track-from-above" ? 0.53 : 1
        return Canvas { context, size in
            let lapRings = LapRings(laps: laps, geometry: geometry, frame: frame)
            let unit = frame.width
            let split = frame.minY + CGFloat(geometry.frontY) * frame.height
            func outline(_ points: [HeroGeometry.Point]) -> Path {
                Path(polyline: points.map { PhotoLayout.point($0.cgPoint, in: frame) }, closed: true)
            }

            // Behind the building: everything above the split that the building does not cover.
            var back = context
            back.clip(to: Path(CGRect(x: 0, y: 0, width: size.width, height: max(split, 0))))
            back.clip(to: outline(geometry.occluder), options: .inverse)
            Self.draw(lapRings, progress: progress, unit: unit, squareness: squareness, in: &back)

            // In front: everything below the split except the foot of the wall.
            var front = context
            front.clip(to: Path(CGRect(x: 0, y: split, width: size.width, height: max(size.height - split, 0))))
            front.clip(to: outline(geometry.frontHidden), options: .inverse)
            Self.draw(lapRings, progress: progress, unit: unit, squareness: squareness, in: &front)
        }
    }

    /// Line widths are shares of the photo width, so they look the same at any size.
    nonisolated private static func draw(
        _ lapRings: LapRings, progress: Double, unit: CGFloat, squareness: Double, in context: inout GraphicsContext
    ) {
        let thin = max(1.2, unit * 0.0019)
        let bright = max(2.2, unit * 0.0037)
        for ring in lapRings.rings(progress: progress) {
            // Below 1, a point on the ellipse moves out towards the corners of its box.
            func shaped(_ point: CGPoint) -> CGPoint {
                let x = Double((point.x - lapRings.center.x) / ring.radiusX)
                let y = Double((point.y - lapRings.center.y) / ring.radiusY)
                return CGPoint(
                    x: lapRings.center.x + ring.radiusX * CGFloat(copysign(pow(abs(x), squareness), x)),
                    y: lapRings.center.y + ring.radiusY * CGFloat(copysign(pow(abs(y), squareness), y)))
            }
            let path = Path(polyline: lapRings.polyline(for: ring).map(shaped), closed: ring.fraction >= 1)
            if ring.isNewest {
                context.strokeLime(path, width: bright, color: .factumLimeBright)
                context.fillDot(at: shaped(lapRings.point(on: ring, fraction: ring.fraction)), radius: max(3.5, unit * 0.007))
            } else {
                context.strokeLime(path, width: thin, opacity: ring.opacity)
            }
        }
    }
}

/// The landmark photo as a graded band that fades into ink above and below, tinted teal.
public struct LandmarkPhotoBand: View {
    private let image: Image
    private let frame: CGRect
    private let container: CGSize

    public init(image: Image, frame: CGRect, container: CGSize) {
        self.image = image
        self.frame = frame
        self.container = container
    }

    public var body: some View {
        ZStack(alignment: .topLeading) {
            Color.factumInk
            image
                .resizable()
                .frame(width: frame.width, height: frame.height)
                .saturation(0.5)
                .contrast(1.22)
                .colorMultiply(Color(white: 0.86))
                .mask {
                    LinearGradient(
                        stops: [
                            .init(color: .clear, location: 0.08),
                            .init(color: .black, location: 0.34),
                            .init(color: .black, location: 0.74),
                            .init(color: .clear, location: 0.98),
                        ],
                        startPoint: .top,
                        endPoint: .bottom
                    )
                }
                .offset(x: frame.minX, y: frame.minY)
            // A filled rectangle, not a bare gradient: with Xcode 27's unified builder a gradient's
            // opacity and blend mode are ambiguous between ShapeStyle and View.
            Rectangle()
                .fill(LinearGradient(
                    stops: [
                        .init(color: Color(TokenColor(hex: 0x0D4A55)), location: 0),
                        .init(color: Color(TokenColor(hex: 0x2D7F86)), location: 0.45),
                        .init(color: Color(TokenColor(hex: 0x5FA39C)), location: 0.7),
                    ],
                    startPoint: .top,
                    endPoint: .bottom
                ))
                .opacity(0.66)
                .blendMode(.multiply)
        }
        .frame(width: container.width, height: container.height, alignment: .topLeading)
        .compositingGroup()
        .clipped()
        .environment(\.layoutDirection, .leftToRight)
        .accessibilityHidden(true)
    }
}

#Preview("Laps") {
    if let geometry = HeroGeometry.load(photoID: "track-from-above") {
        ZStack {
            Color.factumInk
            LandmarkLapsView(image: nil, geometry: geometry, laps: 9.54)
        }
    }
}
#endif
