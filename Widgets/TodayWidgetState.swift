import FactumCore
import Foundation

// What the Today widget shows. Pure Swift (no SwiftUI or WidgetKit), so the rules can be run
// anywhere.

/// Where a widget sits.
enum WidgetPlacement: CaseIterable {
    case homeSmall, homeMedium, lockCircular, lockRectangular, lockInline

    var isLockScreen: Bool {
        switch self {
        case .homeSmall, .homeMedium: false
        case .lockCircular, .lockRectangular, .lockInline: true
        }
    }

    /// The free plan has one widget: the small one on the Home Screen. The rest are Pro.
    var isFree: Bool { self == .homeSmall }
}

struct TodayWidgetState: Equatable {
    enum Message: Equatable {
        /// The stored sentence of today.
        case sentence(String)
        /// No sentence yet: the distance alone.
        case distance
        /// There is a day to see, but its numbers stay off the Lock Screen.
        case ready
        case empty
        /// A Pro widget on the free plan.
        case locked
    }

    var message: Message
    /// "5.2 km". Nil when there is none or it must not be shown.
    var distance: String?
    /// The photo that belongs to the sentence.
    var photoID: String?
    var isExample: Bool

    /// - Parameters:
    ///   - isPro: From the last stored summary, whatever its day. Nil when nothing was ever stored.
    ///   - isPreview: The widget gallery, which shows what the widget looks like, locked or not.
    init(content: TodayContent, isPro: Bool?, placement: WidgetPlacement, isPreview: Bool = false) {
        message = .empty
        isExample = false
        if !isPreview, !placement.isFree, isPro == false {
            message = .locked
            return
        }
        guard let summary = content.summary else { return }
        isExample = summary.isExample
        if placement.isLockScreen, summary.hidesNumbersOnLockScreen ?? true {
            // No figures: not the distance, and not a sentence with digits in it.
            if let headline = content.headline, !Self.hasDigits(headline) {
                message = .sentence(headline)
            } else if content.headline != nil || summary.metres > 0 {
                message = .ready
            }
            return
        }
        distance = content.distance
        if let headline = content.headline {
            message = .sentence(headline)
            photoID = summary.photoID
        } else if content.distance != nil {
            message = .distance
        }
    }

    /// Digits in any script.
    private static func hasDigits(_ text: String) -> Bool {
        text.unicodeScalars.contains { $0.properties.generalCategory == .decimalNumber }
    }
}

enum WidgetPhotoSize {
    static let largestSide = 1400

    /// The longest side, in pixels, that a photo needs to fill `container` (in points) on a screen of
    /// `scale`. Never more than the photo has, and never more than `largestSide`: widget extensions
    /// have very little memory.
    static func maxPixel(
        imageWidth: Double, imageHeight: Double, containerWidth: Double, containerHeight: Double, scale: Double
    ) -> Int {
        guard imageWidth > 0, imageHeight > 0, containerWidth > 0, containerHeight > 0 else { return largestSide }
        let fill = max(containerWidth * scale / imageWidth, containerHeight * scale / imageHeight)
        let longest = max(imageWidth, imageHeight) * min(fill, 1)
        return min(Int(longest.rounded(.up)), largestSide)
    }
}
