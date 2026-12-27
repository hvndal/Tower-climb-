import FactumContent
import FactumCore
import FactumDesign
import ImageIO
import SwiftUI
import UIKit

/// Loads the bundled photos at the size they are shown. Thumbnails get the film grade baked in
/// once, so scrolling does not run a shader over every frame.
actor CollectionPhotoCache {
    static let shared = CollectionPhotoCache()

    private let cache = NSCache<NSString, UIImage>()

    func image(file: String, maxPixel: Int, graded: Bool) -> UIImage? {
        let key = "\(file)|\(maxPixel)|\(graded)" as NSString
        if let cached = cache.object(forKey: key) { return cached }
        guard let url = Bundle.main.url(forResource: file, withExtension: nil),
            let source = CGImageSourceCreateWithURL(url as CFURL, nil)
        else { return nil }
        let options: [CFString: Any] = [
            kCGImageSourceCreateThumbnailFromImageAlways: true,
            kCGImageSourceCreateThumbnailWithTransform: true,
            kCGImageSourceShouldCacheImmediately: true,
            kCGImageSourceThumbnailMaxPixelSize: maxPixel,
        ]
        guard var picture = CGImageSourceCreateThumbnailAtIndex(source, 0, options as CFDictionary) else { return nil }
        if graded, let baked = BakedPhoto.graded(picture, grain: 0) { picture = baked }
        let image = UIImage(cgImage: picture)
        cache.setObject(image, forKey: key)
        return image
    }
}

/// A photo filling its frame around the focal point, or the calm gradient when there is none.
/// Decorative: the words on top say what it is.
struct CollectionPhoto: View {
    let photo: PhotoManifest.Photo?
    var anchor = CGPoint(x: 0.5, y: 0.4)
    @State private var image: UIImage?

    var body: some View {
        ZStack {
            // The gradient sits behind everything, so a cut out subject has a backdrop.
            // Marked as an export so that no animated grain runs in every frame of a scrolling list.
            FactumGradientBackdrop()
                .environment(\.factumIsExport, true)
            if photo != nil, image == nil {
                FactumShimmer()
            }
            if let photo, let image {
                GeometryReader { proxy in
                    let frame = PhotoLayout.aspectFill(
                        image: image.size, container: proxy.size, focalPoint: photo.focalPoint, anchor: anchor)
                    Image(uiImage: image)
                        .resizable()
                        .frame(width: frame.width, height: frame.height)
                        .offset(x: frame.minX, y: frame.minY)
                        .frame(width: proxy.size.width, height: proxy.size.height, alignment: .topLeading)
                        .clipped()
                }
                // Photos are never mirrored.
                .environment(\.layoutDirection, .leftToRight)
                .transition(.opacity)
            }
        }
        .accessibilityHidden(true)
        .task(id: photo?.id) {
            guard let photo else {
                image = nil
                return
            }
            let loaded = await CollectionPhotoCache.shared.image(
                file: photo.file, maxPixel: 1400, graded: photo.isCutout != true)
            withAnimation(.easeOut(duration: Motion.reducedFade)) { image = loaded }
        }
    }
}
