import FactumContent
import FactumCore
import FactumDesign
import ImageIO
import SwiftUI

/// The photo of today's sentence under an ink fade, or the ink and teal gradient without one.
/// Photos are never mirrored.
struct TodayBackground: View {
    @Environment(\.displayScale) private var displayScale
    @Environment(\.colorSchemeContrast) private var contrast
    let photoID: String?

    var body: some View {
        ZStack {
            FactumGradientBackdrop()
            if let photoID, let photo = (try? PhotoManifest.load())?.photo(photoID) {
                GeometryReader { proxy in
                    picture(photo, in: proxy.size)
                }
                // Widgets are small, so the fade is stronger than on a full card: from 30% down it
                // is dark enough for white text over a white photo.
                LinearGradient(
                    stops: [
                        .init(color: .factumInk.opacity(0.3), location: 0),
                        .init(color: .factumInk.opacity(0.66), location: 0.3),
                        .init(color: .factumInk.opacity(0.84), location: 0.55),
                        .init(color: .factumInk.opacity(0.96), location: 1),
                    ],
                    startPoint: .top, endPoint: .bottom)
                if contrast == .increased { Color.factumInk.opacity(0.25) }
            }
        }
        .environment(\.layoutDirection, .leftToRight)
        .accessibilityHidden(true)
    }

    @ViewBuilder private func picture(_ photo: PhotoManifest.Photo, in size: CGSize) -> some View {
        let maxPixel = WidgetPhotoSize.maxPixel(
            imageWidth: Double(photo.width), imageHeight: Double(photo.height),
            containerWidth: size.width, containerHeight: size.height, scale: displayScale)
        // The grade would fill a cutout's transparent background, so cutouts stay as they are.
        if let image = Self.image(file: photo.file, maxPixel: maxPixel, graded: photo.isCutout != true) {
            let frame = PhotoLayout.aspectFill(
                image: CGSize(width: photo.width, height: photo.height), container: size,
                focalPoint: photo.focalPoint, anchor: CGPoint(x: 0.5, y: 0.36))
            Image(decorative: image, scale: 1)
                .resizable()
                .frame(width: frame.width, height: frame.height)
                .offset(x: frame.minX, y: frame.minY)
                .frame(width: size.width, height: size.height, alignment: .topLeading)
                .clipped()
        }
    }

    /// Decodes a small copy straight from the file, never the full photo.
    private static func image(file: String, maxPixel: Int, graded: Bool) -> CGImage? {
        guard let url = Bundle.main.url(forResource: file, withExtension: nil) else { return nil }
        let sourceOptions = [kCGImageSourceShouldCache: false] as CFDictionary
        guard let source = CGImageSourceCreateWithURL(url as CFURL, sourceOptions) else { return nil }
        let options = [
            kCGImageSourceCreateThumbnailFromImageAlways: true,
            kCGImageSourceCreateThumbnailWithTransform: true,
            kCGImageSourceShouldCacheImmediately: true,
            kCGImageSourceThumbnailMaxPixelSize: maxPixel,
        ] as CFDictionary
        guard let small = CGImageSourceCreateThumbnailAtIndex(source, 0, options) else { return nil }
        return graded ? BakedPhoto.graded(small, grain: 0) ?? small : small
    }
}
