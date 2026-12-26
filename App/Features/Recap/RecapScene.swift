// Which photo, drawing and marks each page gets (recap brief, section 4). Nothing is drawn here.

import CoreGraphics
import FactumContent
import FactumCore
import FactumDesign
import UIKit

/// A photo from `Shared/Photos`, which the app target copies into the main bundle.
struct RecapPhoto {
    var info: PhotoManifest.Photo
    var image: UIImage

    var size: CGSize { CGSize(width: info.width, height: info.height) }

    @MainActor
    init?(_ info: PhotoManifest.Photo?) {
        // `UIImage(named:)` keeps its own cache.
        guard let info, let image = UIImage(named: info.file) else { return nil }
        self.info = info
        self.image = image
    }
}

/// What fills the whole screen behind a card.
enum RecapBackdropKind {
    /// The dark gradient, for comparisons without a photo and for the charts.
    case gradient
    case photo(RecapPhoto, fade: BackdropFade)
    /// Lime laps traced around the real building.
    case rings(RecapPhoto, HeroGeometry, laps: Double)
    /// A line of light drawn on the photo, along the thing itself.
    case along(RecapPhoto, points: [[Double]], occluder: [[Double]], crossings: Double)
    /// A tower with its tip in view, and a level line clear above it.
    case tip(RecapPhoto, points: [[Double]], reached: Bool, label: String)
    /// The photo with a level line rising from the ground to the person's height.
    case rising(RecapPhoto, ground: Double, top: Double, ratio: Double, label: String)
    /// The Earth from above, its horizon where the straight up line starts.
    case horizon(RecapPhoto, point: [Double])
}

/// What fills the room between the header and the headline.
enum RecapFigure {
    case none
    case rings(laps: Double)
    case across(crossings: Double, label: String)
    case rising(fraction: Double, label: String)
    case vertical(
        direction: VerticalScaleView.Direction, value: Double, maximum: Double, label: String,
        marks: [VerticalScaleView.Mark])
    case loop(fraction: Double, label: String)
    case cutout(RecapPhoto)
    case hours(values: [Double], labels: [Int: String])
    case days([DayBarsView.Day])
}

struct RecapScene {
    var backdrop: RecapBackdropKind = .gradient
    var figure: RecapFigure = .none
    /// "Towards": a line between the headline and the short line under it.
    var route: (fraction: Double, start: String, end: String)?
    /// Extra speech for a drawing that carries information of its own.
    var spokenValue: String?
    /// How far the light runs before the headline lands. Nil for cards without the gesture.
    var gestureTarget: Double?
}

@MainActor
struct RecapSceneBuilder {
    var recap: Recap
    var writer: RecapWriter
    var photos: PhotoManifest?
    var snapshot: ActivitySnapshot?

    func scene(for page: RecapPage) -> RecapScene {
        switch page.content {
        case .number:
            return RecapScene(backdrop: rolePhoto(
                recap.type == .day ? "dailyNumber" : "weeklyNumber",
                fade: BackdropFade(topShade: 0.5, clearUntil: 0.27, solidFrom: 0.66)))
        case .comparison(let result), .activity(let result):
            var scene = comparison(result)
            scene.gestureTarget = result.verdict.kind == .almost ? RecapStory.fraction(result) : 1
            return scene
        case .share(let result):
            guard let result else {
                return RecapScene(backdrop: rolePhoto(
                    recap.type == .day ? "dailyNumber" : "weeklyNumber", fade: .tall))
            }
            var scene = comparison(result)
            // The picture to share: over a photo the words are enough. A place without one keeps
            // its plain drawing, so the card is not empty.
            scene.route = nil
            if case .gradient = scene.backdrop {} else { scene.figure = .none }
            return scene
        case .busiestHour(let hour, let metres, _):
            return RecapScene(figure: hours(peak: hour, metres: metres))
        case .bestDay:
            return days()
        case .moverType:
            return RecapScene(backdrop: rolePhoto("weeklyType", fade: .card))
        }
    }

    private func rolePhoto(_ role: String, fade: BackdropFade) -> RecapBackdropKind {
        guard let id = photos?.roles[role], let photo = RecapPhoto(photos?.photo(id)) else { return .gradient }
        return .photo(photo, fade: fade)
    }

    // MARK: Comparisons

    private func comparison(_ result: FactumCore.ComparisonResult) -> RecapScene {
        var scene = RecapScene()
        guard let row = writer.row(result.comparisonID) else { return scene }
        let drawing = RecapStory.drawing(for: row, result: result)
        let covered = result.covered.least.metres
        let size = result.size.metres
        let ratio = size > 0 ? covered / size : 1
        let about = L10n.string("recap.climb.about_height", height(covered))

        let found = photos?.overlay(for: row.id)
        if let found, let photo = RecapPhoto(found.photo) {
            let overlay = found.overlay
            switch (overlay.kind, drawing) {
            case (.ring, .around(let laps)):
                if let geometry = HeroGeometry.load(photoID: photo.info.id) {
                    scene.backdrop = .rings(photo, geometry, laps: laps)
                    return scene
                }
            case (.line, _):
                if let points = overlay.points, points.count > 1 {
                    scene.backdrop = .along(
                        photo, points: points, occluder: overlay.occluder ?? [], crossings: RecapStory.laps(result))
                    return scene
                }
            case (.level, .up):
                if let points = overlay.points, points.count > 1 {
                    scene.backdrop = .tip(photo, points: points, reached: ratio >= 1, label: about)
                    return scene
                }
            case (.vertical, .up):
                if let points = overlay.points, points.count > 1 {
                    scene.backdrop = .rising(
                        photo, ground: points[0][1], top: points[1][1], ratio: ratio, label: about)
                    return scene
                }
            case (.vertical, .straightUp):
                if let point = overlay.points?.first, overlay.scaleTopMetres != nil {
                    scene.backdrop = .horizon(photo, point: point)
                }
            default:
                break
            }
        }

        if case .gradient = scene.backdrop,
            let photo = RecapPhoto(found?.photo ?? row.photoID.flatMap { photos?.photo($0) }) {
            if photo.info.isCutout == true {
                scene.figure = .cutout(photo)
            } else {
                scene.backdrop = .photo(photo, fade: .card)
            }
        }

        let isCutout: Bool
        if case .cutout = scene.figure { isCutout = true } else { isCutout = false }

        switch drawing {
        case .around(let laps):
            if !isCutout { scene.figure = .rings(laps: laps) }
        case .across(let crossings):
            if !isCutout { scene.figure = .across(crossings: crossings, label: distance(size)) }
        case .up:
            if !isCutout { scene.figure = .rising(fraction: min(max(ratio, 0.25), 1) * 0.9, label: about) }
        case .straightUp:
            scene.figure = straightUp(row: row, covered: covered, size: size)
        case .straightDown:
            scene.figure = straightDown(row: row, covered: covered, size: size)
        case .loop(let fraction):
            if !isCutout { scene.figure = .loop(fraction: fraction, label: distance(size)) }
        case .towards(let fraction):
            // Thousands of snails are not a route.
            if result.verdict.count <= 12, row.metric != .climb {
                scene.route = (
                    fraction, L10n.string("recap.towards.start"),
                    distance(size * Double(max(result.verdict.count, 1))))
            }
        }
        return scene
    }

    private func catalogMetres(_ id: String) -> Double? { writer.row(id)?.value.metres }

    /// A line from the ground with the quiet marks passed on the way, and where space begins.
    private func straightUp(row: Comparison, covered: Double, size: Double) -> RecapFigure {
        let space = catalogMetres("space_karman_line") ?? 100_000
        let maximum = row.id.hasPrefix("space_") ? max(covered, space) : max(covered, size) * 1.08
        let all: [(Double?, String)] = [
            (catalogMetres("jet_cruise_altitude"), L10n.string("recap.mark.jets")),
            (catalogMetres("weather_balloon_peak"), L10n.string("recap.mark.balloons")),
            (space, L10n.string("recap.mark.space")),
        ]
        let marks = all.compactMap { value, label -> VerticalScaleView.Mark? in
            // Marks already passed, the thing the sentence names, and space itself to look up to.
            // Their labels sit opposite the person's own, so they never collide.
            guard let value, value <= maximum, value <= covered || value == size || value == space,
                value > maximum * 0.05
            else { return nil }
            return VerticalScaleView.Mark(value: value, label: label)
        }
        return .vertical(direction: .up, value: covered, maximum: maximum, label: distance(covered), marks: marks)
    }

    private func straightDown(row: Comparison, covered: Double, size: Double) -> RecapFigure {
        let maximum = max(covered, size)
        let all: [(String, String)] = [
            ("deepest_whale_dive", L10n.string("recap.mark.whale")),
            ("average_ocean_depth", L10n.string("recap.mark.ocean")),
        ]
        let marks = all.compactMap { id, label -> VerticalScaleView.Mark? in
            guard id != row.id, let value = catalogMetres(id), value < covered * 0.9, value > maximum * 0.05
            else { return nil }
            return VerticalScaleView.Mark(value: value, label: label)
        }
        return .vertical(direction: .down, value: covered, maximum: maximum, label: distance(covered), marks: marks)
    }

    // MARK: Charts

    private func hours(peak: Int, metres: Double) -> RecapFigure {
        var values = [Double](repeating: 0, count: 24)
        for bucket in snapshot?.hours ?? [] where values.indices.contains(bucket.hour) {
            values[bucket.hour] += bucket.metres
        }
        // Until Health has answered, the hour the card is about.
        if values.allSatisfy({ $0 == 0 }), values.indices.contains(peak) { values[peak] = metres }
        let labels = Dictionary(uniqueKeysWithValues: [0, 6, 12, 18].map { ($0, writer.hourName($0)) })
        return .hours(values: values, labels: labels)
    }

    private func days() -> RecapScene {
        let wheelchair = recap.number.usesWheelchair
        let miles = FactumFormat.usesMiles(writer.settings.units, locale: writer.locale)
        let totals = snapshot?.days ?? []
        var spoken: [String] = []
        let bars = totals.map { total -> DayBarsView.Day in
            let metres = wheelchair ? total.wheelchairMetres : total.walkingRunningMetres
            let shown = metres / (miles ? 1609.344 : 1000)
            spoken.append("\(writer.weekday(total.day)), \(distance(metres)).")
            return DayBarsView.Day(
                name: writer.shortWeekday(total.day),
                valueText: shown.formatted(
                    .number.precision(.fractionLength(1)).rounded(rule: .down).locale(writer.locale)),
                value: metres)
        }
        guard !bars.isEmpty else { return RecapScene() }
        return RecapScene(figure: .days(bars), spokenValue: spoken.joined(separator: " "))
    }

    // MARK: Formatting

    private func distance(_ metres: Double) -> String { writer.distance(metres) }

    private func height(_ metres: Double) -> String {
        FactumFormat.height(metres, units: writer.settings.units, locale: writer.locale)
    }
}
