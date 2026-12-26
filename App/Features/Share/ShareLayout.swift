// Sizes, safe areas and the sticker's place. Pure, so it can be tested anywhere.

import Foundation

/// The three pictures of section 5. Each is designed on its own, none is a crop of another.
enum ShareFormat: String, CaseIterable, Sendable, Identifiable {
    /// 1080 x 1920, for Stories, TikTok and Snapchat.
    case story
    /// 1080 x 1350, for feeds.
    case post
    /// The sticker on the person's own photo, 1080 wide.
    case sticker

    var id: String { rawValue }
}

/// How a picture looks. Classic is free; the other two come with Pro.
enum ShareStyle: String, CaseIterable, Hashable, Sendable {
    /// The design: the photo, white and lime words; the sticker on a dark tile.
    case classic
    /// No photo behind the words; the sticker without its tile.
    case plain
    /// Ink on lime, with the logo made for lime backgrounds.
    case lime

    var needsPro: Bool { self != .classic }
}

/// All pictures are laid out 360 points wide and rendered at scale 3.
enum ShareLayout {
    static let scale = 3.0
    static let width = 360.0
    static let storyHeight = 640.0
    static let postHeight = 450.0

    /// Story, in output pixels: every word, number and the mark stays between these.
    static let storySafeTop = 270.0
    static let storySafeBottom = 1580.0
    static let storySafeSide = 65.0

    /// Padding around the text of each designed format, in points.
    struct Insets: Equatable, Sendable {
        var top: Double
        var leading: Double
        var bottom: Double
        var trailing: Double
    }

    static let storyInsets = Insets(top: 92, leading: 26, bottom: 115, trailing: 22)
    static let postInsets = Insets(top: 24, leading: 27, bottom: 14, trailing: 20)

    static func insets(_ format: ShareFormat) -> Insets {
        format == .story ? storyInsets : postInsets
    }

    /// The own photo's height to width, kept between a wide 16:9 and a tall 9:16.
    static let photoAspects = (9.0 / 16.0)...(16.0 / 9.0)

    /// Canvas size in points. Whole numbers, so the pixel size is exact.
    static func canvas(_ format: ShareFormat, photoWidth: Double = 0, photoHeight: Double = 0) -> CGSize {
        switch format {
        case .story: return CGSize(width: width, height: storyHeight)
        case .post: return CGSize(width: width, height: postHeight)
        case .sticker:
            guard photoWidth > 0, photoHeight > 0 else { return CGSize(width: width, height: storyHeight) }
            let aspect = min(max(photoHeight / photoWidth, photoAspects.lowerBound), photoAspects.upperBound)
            return CGSize(width: width, height: (width * aspect).rounded())
        }
    }
}

/// Where the person has put the sticker on their photo. Shares of the canvas, so the preview and
/// the exported picture agree at any size.
struct StickerPlacement: Equatable, Sendable {
    /// Centre, 0...1 from the left and from the top.
    var x = 0.5
    var y = 0.66
    var scale = 1.0
    var degrees = -4.0

    static let positionRange = 0.05...0.95
    static let scaleRange = 0.5...1.6

    /// `dx` and `dy` are shares of the canvas. The centre never leaves the picture.
    func moved(dx: Double, dy: Double) -> StickerPlacement {
        var copy = self
        copy.x = Self.clamp(x + dx, to: Self.positionRange)
        copy.y = Self.clamp(y + dy, to: Self.positionRange)
        return copy
    }

    func zoomed(by factor: Double) -> StickerPlacement {
        var copy = self
        guard factor.isFinite, factor > 0 else { return copy }
        copy.scale = Self.clamp(scale * factor, to: Self.scaleRange)
        return copy
    }

    /// Kept within -180 ..< 180.
    func turned(by angle: Double) -> StickerPlacement {
        var copy = self
        guard angle.isFinite else { return copy }
        var total = (degrees + angle).truncatingRemainder(dividingBy: 360)
        if total >= 180 { total -= 360 }
        if total < -180 { total += 360 }
        copy.degrees = total
        return copy
    }

    private static func clamp(_ value: Double, to range: ClosedRange<Double>) -> Double {
        min(max(value, range.lowerBound), range.upperBound)
    }
}
