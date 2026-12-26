import Foundation
#if canImport(CoreGraphics)
import CoreGraphics // CGFloat, CGPoint and friends on Apple platforms; Foundation has them on Linux.
#endif

/// Ring and foreground mask for one landmark photo, in normalized image coordinates, stored as
/// JSON named `<photoID>.geometry.json` (next to the photo, or in this module's resources).
public struct HeroGeometry: Codable, Hashable, Sendable {
    public struct Point: Codable, Hashable, Sendable {
        public var x: Double
        public var y: Double

        public init(x: Double, y: Double) {
            self.x = x
            self.y = y
        }

        public init(from decoder: any Decoder) throws {
            var values = try decoder.unkeyedContainer()
            x = try values.decode(Double.self)
            y = try values.decode(Double.self)
        }

        public func encode(to encoder: any Encoder) throws {
            var values = encoder.unkeyedContainer()
            try values.encode(x)
            try values.encode(y)
        }

        public var cgPoint: CGPoint { CGPoint(x: x, y: y) }
    }

    public struct Placement: Codable, Hashable, Sendable {
        public var widthFactor: Double
        public var imageAnchor: Point
        public var containerAnchor: Point
    }

    public struct Ring: Codable, Hashable, Sendable {
        public var center: Point
        /// Share of the image width.
        public var radiusX: Double
        /// Share of the image height.
        public var radiusY: Double
        /// Growth of `radiusX` per lap, share of the image width.
        public var step: Double
    }

    public var photoID: String
    public var imageWidth: Double
    public var imageHeight: Double
    public var placement: Placement
    public var ring: Ring
    /// Building outline: ring parts behind it are hidden.
    public var occluder: [Point]
    /// Below this height the ring passes in front of the building...
    public var frontY: Double
    /// ...except inside this outline (the foot of the wall).
    public var frontHidden: [Point]

    public var imageSize: CGSize { CGSize(width: imageWidth, height: imageHeight) }

    /// The image frame for this landmark in a container, optionally moving the ring center to
    /// another height (story and post formats).
    public func frame(in container: CGSize, containerAnchorY: Double? = nil, widthFactor: Double? = nil) -> CGRect {
        PhotoLayout.banded(
            image: imageSize,
            container: container,
            widthFactor: CGFloat(widthFactor ?? placement.widthFactor),
            imageAnchor: placement.imageAnchor.cgPoint,
            containerAnchor: CGPoint(
                x: placement.containerAnchor.x,
                y: containerAnchorY ?? placement.containerAnchor.y
            )
        )
    }

    public static func decode(_ data: Data) throws -> HeroGeometry {
        try JSONDecoder().decode(HeroGeometry.self, from: data)
    }

    /// Looks next to the app's photos first, then in this module. nil means there is no
    /// landmark drawing for that photo, so the caller shows the plain version.
    public static func load(photoID: String, bundle: Bundle = .main) -> HeroGeometry? {
        let name = "\(photoID).geometry"
        let url = bundle.url(forResource: name, withExtension: "json")
            ?? Bundle.module.url(forResource: name, withExtension: "json")
        guard let url, let data = try? Data(contentsOf: url) else { return nil }
        return try? decode(data)
    }
}
