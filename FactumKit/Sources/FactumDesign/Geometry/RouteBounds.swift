import FactumCore
import Foundation
#if canImport(CoreGraphics)
import CoreGraphics // CGFloat, CGPoint and friends on Apple platforms; Foundation has them on Linux.
#endif

/// The map region that frames a route with breathing room.
public struct RouteBounds: Hashable, Sendable {
    public var centerLatitude: Double
    public var centerLongitude: Double
    public var latitudeSpan: Double
    public var longitudeSpan: Double

    /// Handles routes crossing the 180th meridian. nil for an empty route.
    public init?(_ points: [RoutePoint], padding: Double = 1.35, minimumSpan: Double = 0.003) {
        let valid = points.filter { abs($0.latitude) <= 90 && abs($0.longitude) <= 180 }
        guard let first = valid.first else { return nil }
        let latitudes = valid.map(\.latitude)
        let longitudes = valid.map { point -> Double in
            var delta = point.longitude - first.longitude
            if delta > 180 { delta -= 360 }
            if delta < -180 { delta += 360 }
            return first.longitude + delta
        }
        let south = latitudes.min() ?? 0, north = latitudes.max() ?? 0
        let west = longitudes.min() ?? 0, east = longitudes.max() ?? 0
        centerLatitude = (south + north) / 2
        var center = (west + east) / 2
        if center > 180 { center -= 360 }
        if center < -180 { center += 360 }
        centerLongitude = center
        latitudeSpan = min(max((north - south) * padding, minimumSpan), 180)
        longitudeSpan = min(max((east - west) * padding, minimumSpan), 360)
    }
}

/// Draws a route without a map (share cards, images, the watch): a flat local projection that
/// keeps shapes true at the route's latitude, fitted inside `size`. Never mirrored.
public enum RouteProjection {
    public static func points(_ route: [RoutePoint], in size: CGSize, inset: CGFloat = 12) -> [CGPoint] {
        let valid = route.filter { abs($0.latitude) <= 90 && abs($0.longitude) <= 180 }
        guard let first = valid.first, size.width > 2 * inset, size.height > 2 * inset else { return [] }
        let scaleX = cos(first.latitude * .pi / 180)
        let flat = valid.map { point -> (x: Double, y: Double) in
            var delta = point.longitude - first.longitude
            if delta > 180 { delta -= 360 }
            if delta < -180 { delta += 360 }
            return (delta * scaleX, first.latitude - point.latitude)
        }
        let minX = flat.map(\.x).min() ?? 0, maxX = flat.map(\.x).max() ?? 0
        let minY = flat.map(\.y).min() ?? 0, maxY = flat.map(\.y).max() ?? 0
        let width = Double(size.width - 2 * inset), height = Double(size.height - 2 * inset)
        let spanX = maxX - minX, spanY = maxY - minY
        let scale: Double
        if spanX <= 0, spanY <= 0 {
            scale = 0
        } else {
            scale = min(spanX > 0 ? width / spanX : .infinity, spanY > 0 ? height / spanY : .infinity)
        }
        let offsetX = Double(inset) + (width - spanX * scale) / 2
        let offsetY = Double(inset) + (height - spanY * scale) / 2
        return flat.map { CGPoint(x: offsetX + ($0.x - minX) * scale, y: offsetY + ($0.y - minY) * scale) }
    }
}
