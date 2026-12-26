import Foundation
#if canImport(CoreGraphics)
import CoreGraphics // CGFloat, CGPoint and friends on Apple platforms; Foundation has them on Linux.
#endif

/// Lap rings around a building. Whole laps are closed rings; the newest is drawn brighter and
/// only to its true fraction. Rings start at the front and run the same way in every language.
public struct LapRings: Hashable, Sendable {
    public struct Ring: Hashable, Sendable {
        public var index: Int
        /// 0...1 of the circle.
        public var fraction: Double
        public var isNewest: Bool
        public var radiusX: CGFloat
        public var radiusY: CGFloat
        public var opacity: Double
    }

    /// More rings than this would smear into a disc.
    public static let maximumRings = 60
    /// Total outward growth allowed, in ring steps.
    static let maximumSpread = 10.0

    public var laps: Double
    public var center: CGPoint
    public var radiusX: CGFloat
    public var radiusY: CGFloat
    public var step: CGFloat

    public init(laps: Double, center: CGPoint, radiusX: CGFloat, radiusY: CGFloat, step: CGFloat) {
        self.laps = min(max(laps.isFinite ? laps : 0, 0), Double(Self.maximumRings))
        self.center = center
        self.radiusX = radiusX
        self.radiusY = radiusY
        self.step = step
    }

    public init(laps: Double, geometry: HeroGeometry, frame: CGRect) {
        self.init(
            laps: laps,
            center: PhotoLayout.point(geometry.ring.center.cgPoint, in: frame),
            radiusX: CGFloat(geometry.ring.radiusX) * frame.width,
            radiusY: CGFloat(geometry.ring.radiusY) * frame.height,
            step: CGFloat(geometry.ring.step) * frame.width
        )
    }

    public var count: Int { Int((laps - 1e-9).rounded(.up)) }

    /// Rings at drawing progress 0...1 (1 = the true number of laps).
    public func rings(progress: Double = 1) -> [Ring] {
        let drawn = laps * min(max(progress, 0), 1)
        let total = count
        guard total > 0, radiusX > 0 else { return [] }
        let spacing = total > 1 ? min(step, step * CGFloat(Self.maximumSpread) / CGFloat(total - 1)) : step
        let flatness = radiusY / radiusX
        return (0..<total).compactMap { index in
            let fraction = min(1, drawn - Double(index))
            guard fraction > 0 else { return nil }
            let rx = radiusX + CGFloat(index) * spacing
            let newest = index == total - 1
            return Ring(
                index: index,
                fraction: fraction,
                isNewest: newest,
                radiusX: rx,
                radiusY: rx * flatness,
                opacity: newest ? 1 : min(0.92, 0.42 + 0.05 * Double(index))
            )
        }
    }

    /// Point on a ring after `fraction` of a lap, starting at the front (bottom) of the ellipse.
    public func point(on ring: Ring, fraction: Double) -> CGPoint {
        let angle = Double.pi / 2 + fraction * 2 * Double.pi
        return CGPoint(
            x: center.x + ring.radiusX * CGFloat(cos(angle)),
            y: center.y + ring.radiusY * CGFloat(sin(angle))
        )
    }

    public func polyline(for ring: Ring, segmentsPerLap: Int = 120) -> [CGPoint] {
        let segments = max(1, Int((Double(segmentsPerLap) * ring.fraction).rounded(.up)))
        return (0...segments).map { point(on: ring, fraction: ring.fraction * Double($0) / Double(segments)) }
    }
}
