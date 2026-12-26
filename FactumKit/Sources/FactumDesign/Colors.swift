#if os(iOS) || os(watchOS)
import SwiftUI

extension Color {
    public init(_ token: TokenColor) {
        self.init(.sRGB, red: token.red, green: token.green, blue: token.blue, opacity: token.opacity)
    }

    public static var factumInk: Color { Color(TokenColor.ink) }
    public static var factumDeepTeal: Color { Color(TokenColor.deepTeal) }
    public static var factumLime: Color { Color(TokenColor.lime) }
    public static var factumLimeBright: Color { Color(TokenColor.limeBright) }
    public static var factumTextPrimary: Color { Color(TokenColor.textPrimary) }
    public static var factumTextSecondary: Color { Color(TokenColor.textSecondary) }
    public static var factumTextDetail: Color { Color(TokenColor.textDetail) }
    public static var factumTextTertiary: Color { Color(TokenColor.textTertiary) }
    public static var factumTextOnLime: Color { Color(TokenColor.textOnLime) }
    public static var factumTrack: Color { Color(TokenColor.track) }
}
#endif
