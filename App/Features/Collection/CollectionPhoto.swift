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

    /// `NSCache` is safe to use from any thread, so a picture already read can be had at once.
    private nonisolated(unsafe) let cache: NSCache<NSString, UIImage> = {
        let cache = NSCache<NSString, UIImage>()
        // Bytes of decoded pixels: a couple of dozen list pictures.
        cache.totalCostLimit = 128 * 1_048_576
        return cache
    }()

    nonisolated func cached(file: String, maxPixel: Int, graded: Bool) -> UIImage? {
        cache.object(forKey: Self.key(file, maxPixel, graded))
    }

    private static func key(_ file: String, _ maxPixel: Int, _ graded: Bool) -> NSString {
        "\(file)|\(maxPixel)|\(graded)" as NSString
    }

    func image(file: String, maxPixel: Int, graded: Bool) -> UIImage? {
        let key = Self.key(file, maxPixel, graded)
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
        cache.setObject(image, forKey: key, cost: picture.bytesPerRow * picture.height)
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
        // Back on screen: a cached picture is there from the first frame, with no second fade.
        .onAppear {
            guard image == nil, let photo else { return }
            image = CollectionPhotoCache.shared.cached(
                file: photo.file, maxPixel: Self.maxPixel, graded: photo.isCutout != true)
        }
        // Off screen only the cache holds the picture, so it can be let go.
        .onDisappear { image = nil }
        .task(id: photo?.id) {
            guard let photo else {
                image = nil
                return
            }
            let loaded = await CollectionPhotoCache.shared.image(
                file: photo.file, maxPixel: Self.maxPixel, graded: photo.isCutout != true)
            guard !Task.isCancelled, loaded !== image else { return }
            withAnimation(Motion.reduced) { image = loaded }
        }
    }

    private static let maxPixel = 1400
}
