import FactumContent
import FactumCore
import FactumDesign
import SwiftUI
import UIKit

/// The words and pictures the Go screens share.
enum GoText {
    static var language: String { Bundle.main.preferredLocalizations.first ?? "en" }

    /// The feat's name as used inside sentences ("the Golden Gate Bridge").
    static func name(_ featID: String) -> String { L10n.string(FeatKeys.name(featID)) }

    static func highlight(_ featID: String) -> String {
        GoLogic.highlight(name(featID), language: language)
    }

    static func standaloneName(_ featID: String) -> String {
        GoLogic.standaloneName(name(featID), language: language, locale: .current)
    }

    /// "You just ran the Golden Gate Bridge."
    static func hit(_ featID: String, activity: RunActivity, wheelchair: Bool) -> String {
        let key = wheelchair ? "go.hit.wheel" : activity == .walk ? "go.hit.walk" : "go.hit.run"
        return L10n.string(key, name(featID))
    }

    /// "Next: York's city walls, 660 m".
    static func next(_ featID: String, inMetres metres: Double, units: UnitsPreference) -> String {
        L10n.string("go.next", name(featID), FactumFormat.distance(metres, units: units))
    }

    /// "One run. Five feats."
    static func summaryHeadline(activity: RunActivity, featCount: Int) -> String {
        let walk = activity == .walk
        if featCount == 0 {
            return L10n.string(walk ? "go.summary.headline.none.walk" : "go.summary.headline.none.run")
        }
        if featCount == 1 {
            return L10n.string(walk ? "go.summary.headline.single.walk" : "go.summary.headline.single.run")
        }
        let pattern = L10n.string(walk ? "go.summary.headline.walk" : "go.summary.headline.run")
        let sentence = ComparisonText.fill(
            pattern: pattern, count: featCount, shownCount: featCount, countsTimes: false,
            language: language, locale: .current)
        return GoLogic.capitalizingSentenceStarts(sentence, locale: .current)
    }
}

/// One of the bundled photos, ready to draw.
struct GoPhoto {
    var image: Image
    var size: CGSize
    var focalPoint: FocalPoint
    /// Transparent background: it needs a backdrop.
    var isCutout: Bool

    @MainActor
    static func load(id: String?, from manifest: PhotoManifest?) -> GoPhoto? {
        guard let id, let photo = manifest?.photo(id), let image = UIImage(named: photo.file) else { return nil }
        return GoPhoto(
            image: Image(uiImage: image), size: image.size, focalPoint: photo.focalPoint,
            isCutout: photo.isCutout ?? false)
    }
}

extension AppModel {
    /// The runner behind the start and live screens.
    var goRunnerPhoto: GoPhoto? { GoPhoto.load(id: photos?.roles["go"], from: photos) }

    func goPhoto(featID: String) -> GoPhoto? {
        GoPhoto.load(id: catalog.feat(id: featID)?.photoID, from: photos)
    }
}

/// A full-bleed photo, or the ink and teal gradient for a feat that has none yet.
struct GoPhotoLayer: View {
    let photo: GoPhoto?
    var fade: BackdropFade = .tall
    var reveal: Double = 1
    var speed: Double = 0

    var body: some View {
        if let photo, photo.isCutout {
            ZStack {
                FactumGradientBackdrop()
                VStack(spacing: 0) {
                    Spacer()
                    photo.image
                        .resizable()
                        .scaledToFit()
                        .factumFilmGrade()
                        .factumReveal(progress: reveal)
                    Spacer()
                    Spacer()
                }
                .environment(\.layoutDirection, .leftToRight)
                InkFade(fade)
            }
            .ignoresSafeArea()
            .accessibilityHidden(true)
        } else if let photo {
            PhotoBackdrop(
                image: photo.image, imageSize: photo.size, focalPoint: photo.focalPoint, fade: fade,
                reveal: reveal, speed: speed, drifts: true)
        } else {
            FactumGradientBackdrop()
        }
    }
}

/// The hit: the landmark goes from nearly black to lit.
struct GoHitBackdrop: View {
    let photo: GoPhoto?
    @State private var light = 0.0

    // Written out: with Xcode 27's @State macro the memberwise initializer may not be synthesized.
    init(photo: GoPhoto?) {
        self.photo = photo
    }

    var body: some View {
        GoPhotoLayer(photo: photo, fade: .card, reveal: light)
            .onAppear {
                withAnimation(.easeOut(duration: Motion.revealDuration)) { light = 1 }
            }
    }
}
