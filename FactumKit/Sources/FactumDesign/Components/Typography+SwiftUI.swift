#if os(iOS) || os(watchOS)
import CoreText
import SwiftUI

/// Archivo with its width and weight axes. The font file is registered with `UIAppFonts`.
enum ArchivoFont {
    private static let weightAxis = 0x7767_6874 // 'wght'
    private static let widthAxis = 0x7764_7468 // 'wdth'
    private static let postScriptName = "Archivo-SemiBold"

    static func make(size: CGFloat, weight: Double, width: Double) -> CTFont? {
        let variation: [NSNumber: NSNumber] = [
            NSNumber(value: weightAxis): NSNumber(value: weight),
            NSNumber(value: widthAxis): NSNumber(value: width),
        ]
        let attributes: [CFString: Any] = [
            kCTFontNameAttribute: postScriptName,
            kCTFontVariationAttribute: variation,
        ]
        let descriptor = CTFontDescriptorCreateWithAttributes(attributes as CFDictionary)
        let font = CTFontCreateWithFontDescriptor(descriptor, size, nil)
        // CoreText substitutes another face when Archivo is not registered.
        guard (CTFontCopyFamilyName(font) as String).hasPrefix("Archivo") else { return nil }
        return font
    }
}

extension Font {
    /// Display type at an exact size. `profile` comes from the string that will be drawn.
    public static func factum(_ spec: TypeSpec, size: CGFloat, profile: ScriptProfile = .archivo) -> Font {
        if profile.usesArchivo, let font = ArchivoFont.make(size: size, weight: spec.weight, width: spec.width) {
            return Font(font)
        }
        let weight: Font.Weight = switch spec.weight {
        case 850...: .black
        case 750...: .heavy
        case 650...: .bold
        default: .semibold
        }
        let system = Font.system(size: size, weight: weight)
        if profile == .archivo || profile == .systemWide {
            if spec.width >= 105 { return system.width(.expanded) }
            if spec.width <= 90 { return system.width(.condensed) }
        }
        return system
    }
}

/// Font, tracking and line height for one string of display type.
struct FactumTypeModifier: ViewModifier {
    let spec: TypeSpec
    let profile: ScriptProfile
    let scales: Bool
    /// Display type is already large, so Dynamic Type grows it less than body text.
    private let maximumScale: CGFloat = 1.35
    @ScaledMetric(relativeTo: .largeTitle) private var unit: CGFloat = 1

    func body(content: Content) -> some View {
        let size = CGFloat(spec.size) * (scales ? min(max(unit, 0.85), maximumScale) : 1)
        let lineHeight = profile.lineHeight(for: spec)
        content
            .font(.factum(spec, size: size, profile: profile))
            .tracking(profile.allowsTracking ? CGFloat(spec.tracking) * size : 0)
            .lineHeight(lineHeight.map { AttributedString.LineHeight.multiple(factor: CGFloat($0)) })
    }
}

extension View {
    /// Applies display type for `text`, the already localized string being shown.
    public func factumType(_ spec: TypeSpec, for text: String, scales: Bool = true) -> some View {
        modifier(FactumTypeModifier(spec: spec, profile: .of(text), scales: scales))
    }
}
#endif
