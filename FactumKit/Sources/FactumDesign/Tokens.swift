// Design tokens. Pure Swift so they can be tested on any platform.
// Values come from brief/design/source/*.html (393 x 852 pt artboard).

import Foundation

public struct TokenColor: Hashable, Sendable {
    public let red: Double
    public let green: Double
    public let blue: Double
    public let opacity: Double

    public init(hex: UInt32, opacity: Double = 1) {
        red = Double((hex >> 16) & 0xFF) / 255
        green = Double((hex >> 8) & 0xFF) / 255
        blue = Double(hex & 0xFF) / 255
        self.opacity = opacity
    }

    public func opacity(_ value: Double) -> TokenColor {
        TokenColor(red: red, green: green, blue: blue, opacity: value)
    }

    private init(red: Double, green: Double, blue: Double, opacity: Double) {
        self.red = red
        self.green = green
        self.blue = blue
        self.opacity = opacity
    }

    /// WCAG relative luminance (ignores opacity).
    public var luminance: Double {
        func linear(_ c: Double) -> Double {
            c <= 0.04045 ? c / 12.92 : pow((c + 0.055) / 1.055, 2.4)
        }
        return 0.2126 * linear(red) + 0.7152 * linear(green) + 0.0722 * linear(blue)
    }

    /// WCAG contrast ratio against another opaque color.
    public func contrast(against other: TokenColor) -> Double {
        let a = luminance, b = other.luminance
        return (max(a, b) + 0.05) / (min(a, b) + 0.05)
    }

    public static let ink = TokenColor(hex: 0x050E14)
    public static let deepTeal = TokenColor(hex: 0x07343A)
    /// Lime means "you".
    public static let lime = TokenColor(hex: 0xC6FF3D)
    /// The newest lap ring.
    public static let limeBright = TokenColor(hex: 0xE9FFB0)
    public static let textPrimary = TokenColor(hex: 0xFFFFFF)
    public static let textSecondary = TokenColor(hex: 0xFFFFFF, opacity: 0.82)
    public static let textDetail = TokenColor(hex: 0xFFFFFF, opacity: 0.84)
    public static let textTertiary = TokenColor(hex: 0xFFFFFF, opacity: 0.68)
    public static let textOnLime = TokenColor(hex: 0x0B0B10)
    public static let track = TokenColor(hex: 0xFFFFFF, opacity: 0.30)
    public static let trackDim = TokenColor(hex: 0xFFFFFF, opacity: 0.22)
    public static let segmentIdle = TokenColor(hex: 0xFFFFFF, opacity: 0.28)
    public static let mapBackground = TokenColor(hex: 0x0A2026)
    public static let mapRoad = TokenColor(hex: 0x17363D)
    public static let columnTop = TokenColor(hex: 0xCFD8D6)
    public static let columnBottom = TokenColor(hex: 0x5D7276)
}

public enum Metrics {
    public static let textMargin: Double = 28
    /// Headlines may run closer to the trailing edge than to the leading one.
    public static let headlineTrailing: Double = 16
    public static let detailTrailing: Double = 34
    public static let buttonMargin: Double = 24
    public static let buttonHeight: Double = 60
    public static let buttonCornerRadius: Double = 30
    public static let minimumHitTarget: Double = 44
    public static let circleButton: Double = 36
    public static let storyBarInset: Double = 20
    public static let storyBarGap: Double = 5
    public static let storyBarHeight: Double = 3
    public static let storyBarCornerRadius: Double = 2
    /// The top of every card is shaded this far so white text keeps 4.5:1.
    public static let topShadeHeight: Double = 190
    public static let shareBarHeight: Double = 112
    public static let shareBarCornerRadius: Double = 34
    public static let shareBarItemWidth: Double = 66
    public static let shareBarCircle: Double = 50
    public static let liveBarHeight: Double = 64
    public static let liveBarCornerRadius: Double = 32
    /// Width of the design artboard the measurements were taken on.
    public static let artboardWidth: Double = 393
    public static let artboardHeight: Double = 852
}
