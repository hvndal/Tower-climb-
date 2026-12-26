import Foundation
#if canImport(CoreGraphics)
import CoreGraphics // CGFloat, CGPoint and friends on Apple platforms; Foundation has them on Linux.
#endif

/// Geometry of the flat drawings. `mirrored` flips progress for right-to-left languages.
public enum LineMath {
    /// A length crossed back and forth: one leg per started crossing, alternating direction.
    public struct Leg: Hashable, Sendable {
        public var start: CGPoint
        public var end: CGPoint
    }

    /// Legs for `crossings` lengths (2.4 = two full legs and part of a third), drawn to
    /// `progress`. Legs stack upwards by `spacing` so each return stays visible.
    public static func across(
        crossings: Double,
        progress: Double = 1,
        width: CGFloat,
        baseline: CGFloat,
        spacing: CGFloat = 12,
        mirrored: Bool = false,
        maximumLegs: Int = 8
    ) -> [Leg] {
        let total = max(0, crossings.isFinite ? crossings : 0)
        let drawn = min(total, Double(maximumLegs)) * min(max(progress, 0), 1)
        let legs = Int((drawn - 1e-9).rounded(.up))
        guard legs > 0, width > 0 else { return [] }
        return (0..<legs).map { index in
            let fraction = CGFloat(min(1, drawn - Double(index)))
            let y = baseline - CGFloat(index) * spacing
            let forward = index % 2 == 0
            var from: CGFloat = forward ? 0 : width
            var to: CGFloat = forward ? fraction * width : width - fraction * width
            if mirrored {
                from = width - from
                to = width - to
            }
            return Leg(start: CGPoint(x: from, y: y), end: CGPoint(x: to, y: y))
        }
    }

    /// End of a progress line that stops at its true share of `width`.
    public static func towards(fraction: Double, width: CGFloat, mirrored: Bool = false) -> Leg {
        let length = CGFloat(min(max(fraction, 0), 1)) * width
        return Leg(
            start: CGPoint(x: mirrored ? width : 0, y: 0),
            end: CGPoint(x: mirrored ? width - length : length, y: 0)
        )
    }

    /// Height on a vertical scale that runs from `from` (value 0) to `to` (value `maximum`).
    public static func height(of value: Double, maximum: Double, from: CGFloat, to: CGFloat) -> CGFloat {
        guard maximum > 0 else { return from }
        return from + (to - from) * CGFloat(min(max(value / maximum, 0), 1))
    }

    /// The flat loop used for ring railways: a stadium starting on the top edge, run clockwise.
    public struct Loop: Hashable, Sendable {
        public var size: CGSize
        public var mirrored: Bool
        /// Share of the width (from the leading edge) where the loop starts.
        static let startShare: CGFloat = 190.0 / 337.0
        static let inset: CGFloat = 3

        public init(size: CGSize, mirrored: Bool = false) {
            self.size = size
            self.mirrored = mirrored
        }

        var radius: CGFloat { max(0, (size.height - 2 * Self.inset) / 2) }
        var straight: CGFloat { max(0, size.width - 2 * (Self.inset + radius)) }

        public var length: CGFloat { 2 * straight + 2 * .pi * radius }

        /// Point after `fraction` of the way round.
        public func point(at fraction: Double) -> CGPoint {
            let r = radius
            let left = Self.inset + r
            let right = size.width - Self.inset - r
            let top = Self.inset
            let bottom = size.height - Self.inset
            let start = min(max(size.width * Self.startShare, left), right)
            var d = CGFloat(min(max(fraction, 0), 1)) * length
            var result = CGPoint(x: start, y: top)
            let half = .pi * r
            if d <= right - start {
                result = CGPoint(x: start + d, y: top)
            } else {
                d -= right - start
                if d <= half {
                    let a = r > 0 ? d / r : 0
                    result = CGPoint(x: right + r * sin(a), y: top + r - r * cos(a))
                } else {
                    d -= half
                    if d <= straight {
                        result = CGPoint(x: right - d, y: bottom)
                    } else {
                        d -= straight
                        if d <= half {
                            let a = r > 0 ? d / r : 0
                            result = CGPoint(x: left - r * sin(a), y: bottom - r + r * cos(a))
                        } else {
                            result = CGPoint(x: left + (d - half), y: top)
                        }
                    }
                }
            }
            if mirrored { result.x = size.width - result.x }
            return result
        }

        public func polyline(to fraction: Double, segments: Int = 160) -> [CGPoint] {
            let end = min(max(fraction, 0), 1)
            let count = max(1, Int((Double(segments) * end).rounded(.up)))
            return (0...count).map { point(at: end * Double($0) / Double(count)) }
        }
    }
}
