import FactumCore
import Foundation
#if canImport(CoreGraphics)
import CoreGraphics // CGFloat, CGPoint and friends on Apple platforms; Foundation has them on Linux.
#endif

/// Where a photo lands in its container. Photos are never mirrored, so all of this is in
/// left-to-right coordinates.
public enum PhotoLayout {
    /// Aspect fill that keeps the focal point as close to `anchor` (normalized container point)
    /// as possible without uncovering an edge.
    public static func aspectFill(
        image: CGSize,
        container: CGSize,
        focalPoint: FocalPoint = FocalPoint(),
        anchor: CGPoint = CGPoint(x: 0.5, y: 0.5),
        zoom: CGFloat = 1
    ) -> CGRect {
        guard image.width > 0, image.height > 0, container.width > 0, container.height > 0 else { return .zero }
        let scale = max(container.width / image.width, container.height / image.height) * max(zoom, 1)
        let width = image.width * scale
        let height = image.height * scale
        let x = min(max(anchor.x * container.width - CGFloat(focalPoint.x) * width, container.width - width), 0)
        let y = min(max(anchor.y * container.height - CGFloat(focalPoint.y) * height, container.height - height), 0)
        return CGRect(x: x, y: y, width: width, height: height)
    }

    /// A band placement: the photo is `widthFactor` container widths wide and `imageAnchor`
    /// sits exactly on `containerAnchor`. Edges may show and are faded to ink by the caller.
    public static func banded(
        image: CGSize,
        container: CGSize,
        widthFactor: CGFloat,
        imageAnchor: CGPoint,
        containerAnchor: CGPoint
    ) -> CGRect {
        guard image.width > 0, image.height > 0 else { return .zero }
        let width = container.width * widthFactor
        let height = width * image.height / image.width
        return CGRect(
            x: containerAnchor.x * container.width - imageAnchor.x * width,
            y: containerAnchor.y * container.height - imageAnchor.y * height,
            width: width,
            height: height
        )
    }

    /// Maps a normalized image point into the container.
    public static func point(_ normalized: CGPoint, in frame: CGRect) -> CGPoint {
        CGPoint(x: frame.minX + normalized.x * frame.width, y: frame.minY + normalized.y * frame.height)
    }
}
