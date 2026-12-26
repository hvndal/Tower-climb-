import FactumContent
import FactumCore
import FactumDesign
import SwiftUI
import UIKit

/// The pre-rendered, graded photos of `Watch/Photos` (see scripts/build_watch_images.py): watchOS
/// has no Metal.
enum WatchPhotos {
    static func image(_ photo: PhotoManifest.Photo) -> UIImage? {
        UIImage(named: "watch-\(photo.file)")
    }
}

/// A full-screen photo that fades to ink where the text sits. Never mirrored.
struct WatchBackdrop: View {
    var photo: PhotoManifest.Photo?
    /// 0...1 for the reveal light.
    var reveal: Double = 1
    /// How much of the photo shows through the dark.
    var strength: Double = 1
    /// Where the ink becomes solid, as a share of the height.
    var solidFrom: Double = 0.78
    /// Lap rings around the landmark, for a photo that has them.
    var rings: (geometry: HeroGeometry, laps: Double)?

    @Environment(\.isLuminanceReduced) private var isLuminanceReduced

    /// Height of the landmark's centre when rings are drawn around it.
    private let ringAnchorY = 0.36

    var body: some View {
        ZStack {
            FactumGradientBackdrop()
            if let photo, let image = WatchPhotos.image(photo) {
                picture(photo, image)
                    .factumReveal(progress: reveal)
                    // Wrist down: keep it dim.
                    .opacity(isLuminanceReduced ? strength * 0.35 : strength)
            }
            LinearGradient(
                stops: [
                    .init(color: .factumInk.opacity(0.5), location: 0),
                    .init(color: .factumInk.opacity(0.05), location: 0.28),
                    .init(color: .factumInk.opacity(0.35), location: min(solidFrom - 0.2, 0.5)),
                    .init(color: .factumInk.opacity(0.92), location: solidFrom),
                    .init(color: .factumInk, location: 1),
                ],
                startPoint: .top,
                endPoint: .bottom
            )
        }
        .environment(\.layoutDirection, .leftToRight)
        .ignoresSafeArea()
        .accessibilityHidden(true)
    }

    private func picture(_ photo: PhotoManifest.Photo, _ image: UIImage) -> some View {
        GeometryReader { proxy in
            if let rings {
                LandmarkLapsView(
                    image: Image(uiImage: image), geometry: rings.geometry, laps: rings.laps,
                    containerAnchorY: ringAnchorY)
            } else if photo.isCutout == true {
                // A cut out figure is shown whole, not cropped to the screen.
                Image(uiImage: image)
                    .resizable()
                    .scaledToFit()
                    .padding(.horizontal, 8)
                    .position(x: proxy.size.width / 2, y: proxy.size.height * 0.3)
            } else {
                let frame = PhotoLayout.aspectFill(
                    image: image.size, container: proxy.size, focalPoint: photo.focalPoint,
                    anchor: CGPoint(x: 0.5, y: 0.34))
                Image(uiImage: image)
                    .resizable()
                    .frame(width: frame.width, height: frame.height)
                    .offset(x: frame.minX, y: frame.minY)
                    .frame(width: proxy.size.width, height: proxy.size.height, alignment: .topLeading)
                    .clipped()
            }
        }
    }
}

/// The thin lime line that fills towards the next feat.
struct WatchProgressLine: View {
    var progress: Double
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        GeometryReader { proxy in
            ZStack(alignment: .leading) {
                Capsule().fill(Color(TokenColor.track))
                Capsule()
                    .fill(Color.factumLime)
                    .frame(width: proxy.size.width * min(1, max(0, progress)))
            }
        }
        .frame(height: 5)
        .animation(reduceMotion ? nil : .smooth(duration: 0.8), value: progress)
        .accessibilityHidden(true)
    }
}
