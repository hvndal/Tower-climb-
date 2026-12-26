// Bitmaps: decoding, the baked film look, ImageRenderer and the JPEG file.

import CoreGraphics
import CoreTransferable
import FactumDesign
import Foundation
import ImageIO
import SwiftUI
import UniformTypeIdentifiers

/// A bitmap passed between the background decoder and the screen. A CGImage never changes.
struct ShareBitmap: @unchecked Sendable {
    let image: CGImage

    var size: CGSize { CGSize(width: image.width, height: image.height) }
}

/// A photo from `PhotosPicker`, taken as raw bytes so HEIC works (`Image` only takes PNG and JPEG).
struct PickedPhoto: Transferable, Sendable {
    let data: Data

    static var transferRepresentation: some TransferRepresentation {
        DataRepresentation(importedContentType: .image) { data in PickedPhoto(data: data) }
    }
}

enum ShareImages {
    /// A photo that ships with the app. `graded` bakes in the film grade, because ImageRenderer
    /// cannot draw shaders.
    @concurrent
    static func bundled(file: String, graded: Bool) async -> ShareBitmap? {
        let name = (file as NSString).deletingPathExtension
        let type = (file as NSString).pathExtension
        guard let url = Bundle.main.url(forResource: name, withExtension: type),
            let source = CGImageSourceCreateWithURL(url as CFURL, nil),
            let image = downsampled(source, maxPixels: 2400)
        else { return nil }
        // No grain: it makes the file much bigger and apps recompress it into mush.
        guard graded, let baked = BakedPhoto.graded(image, grain: 0) else { return ShareBitmap(image: image) }
        return ShareBitmap(image: baked)
    }

    /// The person's own photo, upright and no larger than needed. Only the pixels are kept, so its
    /// location and camera data never reach the picture that is shared.
    @concurrent
    static func picked(_ data: Data) async -> ShareBitmap? {
        guard let source = CGImageSourceCreateWithData(data as CFData, nil),
            let image = downsampled(source, maxPixels: 3200)
        else { return nil }
        return ShareBitmap(image: image)
    }

    /// The file that is shared or saved: JPEG, under 5 MB, without metadata.
    @concurrent
    static func jpeg(_ bitmap: ShareBitmap) async -> Data? {
        ShareJPEG.encode { quality in
            let data = NSMutableData()
            guard let destination = CGImageDestinationCreateWithData(
                data as CFMutableData, UTType.jpeg.identifier as CFString, 1, nil)
            else { return nil }
            let properties: [CFString: Any] = [kCGImageDestinationLossyCompressionQuality: quality]
            CGImageDestinationAddImage(destination, bitmap.image, properties as CFDictionary)
            guard CGImageDestinationFinalize(destination) else { return nil }
            return data as Data
        }
    }

    private static func downsampled(_ source: CGImageSource, maxPixels: Int) -> CGImage? {
        let options: [CFString: Any] = [
            kCGImageSourceCreateThumbnailFromImageAlways: true,
            // Applies the camera's orientation.
            kCGImageSourceCreateThumbnailWithTransform: true,
            kCGImageSourceThumbnailMaxPixelSize: maxPixels,
            kCGImageSourceShouldCacheImmediately: true,
        ]
        return CGImageSourceCreateThumbnailAtIndex(source, 0, options as CFDictionary)
    }
}

@MainActor
enum ShareRenderer {
    /// `size` is in points; the picture comes out three times as large.
    static func image(_ view: some View, size: CGSize, direction: LayoutDirection, locale: Locale) -> ShareBitmap? {
        let renderer = ImageRenderer(
            content: view
                .frame(width: size.width, height: size.height)
                .environment(\.layoutDirection, direction)
                .environment(\.locale, locale))
        renderer.scale = CGFloat(ShareLayout.scale)
        renderer.proposedSize = ProposedViewSize(size)
        renderer.isOpaque = true
        return renderer.cgImage.map { ShareBitmap(image: $0) }
    }
}
