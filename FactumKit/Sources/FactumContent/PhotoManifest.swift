import FactumCore
import Foundation

/// The photos that ship, and where things are in them. The image files are in `Shared/Photos/`,
/// which the iPhone app and widgets copy into their main bundle.
///
/// All coordinates are 0...1 from the left and from the top of the image. Photos are never mirrored.
public struct PhotoManifest: Codable, Hashable, Sendable {
    public struct Photo: Identifiable, Codable, Hashable, Sendable {
        /// The `photoID` of a `Comparison` or `Feat`, and the file name without extension.
        public var id: String
        public var file: String
        public var width: Int
        public var height: Int
        /// Keep this point in view when cropping.
        public var focalPoint: FocalPoint
        public var licence: String
        /// Something to sort out before release. Not for the screen.
        public var releaseNote: String?
        /// The background is transparent, so it needs a backdrop behind it.
        public var isCutout: Bool?
        public var overlays: [Overlay]
    }

    /// Something drawn on a landmark for particular comparisons or feats.
    public struct Overlay: Codable, Hashable, Sendable {
        public enum Kind: String, Codable, Hashable, Sendable {
            /// Laps around a building, see `ring` and `occluder`.
            case ring
            /// A path along the thing, drawn from the first point.
            case line
            /// A level measuring line.
            case level
            /// A measuring line drawn from the first point (the ground or the water) to the second.
            case vertical
        }

        public struct Ring: Codable, Hashable, Sendable {
            /// `[x, y]`.
            public var center: [Double]
            /// Share of the image width.
            public var radiusX: Double
            /// Share of the image height.
            public var radiusY: Double
            /// Growth of `radiusX` per lap, share of the image width.
            public var step: Double
        }

        public var kind: Kind
        public var itemIDs: [String]
        public var ring: Ring?
        /// `[x, y]` pairs.
        public var points: [[Double]]?
        /// Foreground mask: what is drawn is hidden inside this polygon of `[x, y]` pairs.
        public var occluder: [[Double]]?
        /// For a vertical line that stands for a fixed height: the height at its second point.
        public var scaleTopMetres: Double?
    }

    public var photos: [Photo]
    /// Background photos by screen: "onboarding", "go", "dailyNumber", "weeklyNumber", "weeklyType",
    /// "weeklyMarathon", "alternativeRunner".
    public var roles: [String: String]

    public func photo(_ id: String) -> Photo? { photos.first { $0.id == id } }

    public func overlay(for itemID: String) -> (photo: Photo, overlay: Overlay)? {
        for photo in photos {
            if let overlay = photo.overlays.first(where: { $0.itemIDs.contains(itemID) }) {
                return (photo, overlay)
            }
        }
        return nil
    }

    public static func load() throws -> PhotoManifest {
        try BundledContent.decode(PhotoManifest.self, from: "photos")
    }
}
