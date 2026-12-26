import Foundation

/// The kinds of large text in the designs. Body text, buttons and controls use SF Pro.
public struct TypeSpec: Hashable, Sendable {
    /// Point size at the default Dynamic Type setting.
    public var size: Double
    /// Archivo `wght` axis, 100...900.
    public var weight: Double
    /// Archivo `wdth` axis, 62...125.
    public var width: Double
    /// Tracking as a share of the size.
    public var tracking: Double
    /// Line height as a multiple of the size.
    public var lineHeight: Double

    public init(size: Double, weight: Double, width: Double = 100, tracking: Double = -0.03, lineHeight: Double = 1) {
        self.size = size
        self.weight = weight
        self.width = width
        self.tracking = tracking
        self.lineHeight = lineHeight
    }

    public func sized(_ newSize: Double) -> TypeSpec {
        var copy = self
        copy.size = newSize
        return copy
    }

    public static let hero = TypeSpec(size: 250, weight: 900, tracking: -0.05, lineHeight: 0.8)
    public static let heroDaily = TypeSpec(size: 176, weight: 900, width: 88, tracking: -0.05, lineHeight: 0.8)
    public static let heroWeekly = TypeSpec(size: 150, weight: 900, width: 84, tracking: -0.05, lineHeight: 0.8)
    public static let heroLive = TypeSpec(size: 158, weight: 900, width: 88, tracking: -0.05, lineHeight: 0.8)
    public static let heroUnit = TypeSpec(size: 60, weight: 880, tracking: -0.02)
    public static let revealHeadline = TypeSpec(size: 50, weight: 880, width: 112)
    public static let restHeadline = TypeSpec(size: 45, weight: 880, width: 112)
    public static let cardHeadline = TypeSpec(size: 42, weight: 880, width: 112)
    public static let shareHeadline = TypeSpec(size: 38, weight: 880, width: 112)
    public static let goalLine = TypeSpec(size: 34, weight: 880, width: 112, lineHeight: 1.04)
    public static let wordmark = TypeSpec(size: 19, weight: 880, width: 118, tracking: -0.02)
}

/// Which face and spacing a string needs. Archivo only has Latin (including Vietnamese), so any
/// other script uses the system font at its heaviest weight.
public enum ScriptProfile: Hashable, Sendable {
    /// Every character is in Archivo.
    case archivo
    /// Cyrillic, Greek and other alphabets the system font can set wide and tight.
    case systemWide
    /// Chinese, Japanese, Korean.
    case cjk
    /// Arabic, Persian, Urdu, Hebrew.
    case rightToLeft
    /// Indian scripts, Thai and other scripts with marks above and below the line.
    case tall

    public var usesArchivo: Bool { self == .archivo }

    /// Negative tracking breaks joined scripts and crowds ideographs.
    public var allowsTracking: Bool { self == .archivo || self == .systemWide }

    /// nil means "leave the system line height alone" so vowel marks are never clipped.
    public func lineHeight(for spec: TypeSpec) -> Double? {
        switch self {
        case .archivo, .systemWide: spec.lineHeight
        case .cjk: max(spec.lineHeight, 1.15)
        case .rightToLeft, .tall: nil
        }
    }

    public static func of(_ text: String) -> ScriptProfile {
        var wide = false
        var cjk = false
        for scalar in text.unicodeScalars {
            let value = scalar.value
            if isNeutral(value) { continue }
            switch value {
            case 0x0590...0x08FF, 0xFB1D...0xFDFF, 0xFE70...0xFEFE:
                return .rightToLeft
            case 0x0900...0x0EFF, 0x0F00...0x109F, 0x1780...0x17FF:
                return .tall
            case 0x1100...0x11FF, 0x2E80...0x9FFF, 0xAC00...0xD7AF, 0xF900...0xFAFF, 0xFF00...0xFFEF,
                 0x20000...0x3FFFF:
                cjk = true
            default:
                if !archivoCovers(value) { wide = true }
            }
        }
        if cjk { return .cjk }
        return wide ? .systemWide : .archivo
    }

    /// Whitespace and invisible formatting characters do not decide the face.
    private static func isNeutral(_ value: UInt32) -> Bool {
        switch value {
        case 0x09, 0x0A, 0x0D, 0x20, 0xA0, 0xAD, 0x200B...0x200F, 0x2028...0x202F, 0x2060...0x2069, 0xFEFF:
            true
        default:
            false
        }
    }

    static func archivoCovers(_ value: UInt32) -> Bool {
        archivoRanges.contains { $0.contains(value) }
    }

    /// Character map of Shared/Resources/Fonts/Archivo-Variable.ttf (private use area left out).
    private static let archivoRanges: [ClosedRange<UInt32>] = {
        let table = """
        20-7E A0-17F 18F 192 19D 1A0-1A1 1AF-1B0 1C4-1DC 1E6-1E7 1EA-1EB 1FA-21B 22A-22D 230-233 237 259 272 \
        2B9-2BA 2BC 2C6-2C7 2C9 2D8-2DD 300-304 306-30C 30F 311-313 31B 323-324 326-328 32E 331 335-338 394 3A9 \
        3BC 3C0 1E24-1E25 1E62-1E63 1E6C-1E6D 1E80-1E85 1E9E 1EA0-1EF9 2009 2010-2011 2013-2015 2017-201A \
        201C-201E 2020-2022 2026 2030 2032-2033 2039-203A 203E 2044 2052 2070 2074-2079 207F-2089 2099 20A1 \
        20A3-20A4 20A6-20A7 20A9 20AB-20AD 20B1-20B2 20B5 20B9-20BA 20BC-20BD 2105 2113 2116-2117 2122 2126 \
        212E 2190-2195 21A8 2202 2205-2206 220F 2211-2212 2215 2219-221A 221E-221F 2229 222B 2248 2260-2261 \
        2264-2265 2302 2310 2320-2321 25CA 27E8-27E9 FB01-FB02
        """
        return table.split(whereSeparator: \.isWhitespace).compactMap { item in
            let ends = item.split(separator: "-").compactMap { UInt32($0, radix: 16) }
            guard let low = ends.first, let high = ends.last, low <= high else { return nil }
            return low...high
        }
    }()
}

/// Finds the lime part of a headline. Both strings are already localized.
public enum HeadlineHighlight {
    public static func range(in text: String, highlight: String?) -> Range<String.Index>? {
        guard let highlight, !highlight.isEmpty else { return nil }
        return text.range(of: highlight)
            ?? text.range(of: highlight, options: [.caseInsensitive, .diacriticInsensitive])
    }
}
