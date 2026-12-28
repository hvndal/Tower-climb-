#if os(iOS) || os(watchOS)
import SwiftUI

/// Heavy wide white headline with one lime part.
public struct LimeHeadline: View {
    private let text: String
    private let highlight: String?
    private let spec: TypeSpec
    @Environment(\.dynamicTypeSize) private var typeSize

    /// - Parameters:
    ///   - text: The whole localized sentence.
    ///   - highlight: The localized part of `text` to draw in lime.
    public init(_ text: String, highlight: String? = nil, spec: TypeSpec = .cardHeadline) {
        self.text = text
        self.highlight = highlight
        self.spec = spec
    }

    public var body: some View {
        Text(attributed)
            .factumType(fittedSpec, for: text)
            .foregroundStyle(Color.factumTextPrimary)
            .multilineTextAlignment(.leading)
            .minimumScaleFactor(0.6)
            .accessibilityAddTraits(.isHeader)
    }

    /// Smaller when one word, such as "Latinoamericana", would otherwise break in the middle.
    /// Languages written without spaces wrap anywhere and keep their size.
    private var fittedSpec: TypeSpec {
        let longest = text.split(whereSeparator: { $0.isWhitespace || $0 == "-" }).map(\.count).max() ?? 0
        // Fewer letters fit on a line once the text is at an accessibility size.
        let fits = typeSize.isAccessibilitySize ? 8 : 11
        guard text.contains(" ") || !Self.wrapsAnywhere(text), longest > fits, longest <= 24 else { return spec }
        return spec.sized(spec.size * max(Double(fits) / Double(longest), 0.6))
    }

    /// Chinese, Japanese, Thai, Lao, Myanmar and Khmer, which wrap without spaces. A single German
    /// word with its full stop, such as "zurückgelegt.", does not.
    private static func wrapsAnywhere(_ text: String) -> Bool {
        text.unicodeScalars.contains {
            switch $0.value {
            case 0x0E00...0x0EFF, 0x1000...0x109F, 0x1780...0x17FF, 0x2E80...0x9FFF, 0xF900...0xFAFF,
                0xFF00...0xFFEF:
                true
            default:
                false
            }
        }
    }

    private var attributed: AttributedString {
        var result = AttributedString(text)
        if var range = HeadlineHighlight.range(in: text, highlight: highlight) {
            // A full stop straight after the lime words is lime too.
            if text[range.upperBound...].allSatisfy(\.isPunctuation) { range = range.lowerBound..<text.endIndex }
            if let lime = Range(range, in: result) {
                result[lime].foregroundColor = Color.factumLime
            }
        }
        return result
    }
}

/// The short line under a headline, in SF Pro.
public struct DetailText: View {
    private let text: String
    // The initializer supplies the value and the text style: the wrapper takes no arguments here.
    @ScaledMetric private var size: CGFloat
    @FactumEffects private var effects

    public init(_ text: String, size: CGFloat = 18) {
        self.text = text
        _size = ScaledMetric(wrappedValue: size, relativeTo: .body)
    }

    public var body: some View {
        Text(text)
            .font(.system(size: size, weight: .semibold))
            .lineSpacing(size * 0.1)
            .foregroundStyle(effects.increaseContrast ? Color.factumTextPrimary : Color.factumTextDetail)
            .multilineTextAlignment(.leading)
    }
}

/// The giant number. Shrinks to fit its width; never wraps.
public struct HeroNumber: View {
    private let value: String
    private let unit: String?
    private let spec: TypeSpec

    private let rolls: Bool
    private let countsDown: Bool
    @FactumEffects private var effects

    /// `value` and `unit` come from the system formatters. `rolls` animates the digits on a change,
    /// upwards, or downwards with `countsDown`. Reduce Motion: they crossfade.
    public init(
        _ value: String,
        unit: String? = nil,
        spec: TypeSpec = .hero,
        rolls: Bool = true,
        countsDown: Bool = false
    ) {
        self.rolls = rolls
        self.countsDown = countsDown
        self.value = value
        self.unit = unit
        self.spec = spec
    }

    public var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: 12) {
            Text(value)
                .monospacedDigit()
                // Digits roll when the number changes.
                .contentTransition(effects.movesContent ? .numericText(countsDown: countsDown) : .opacity)
                .animation(rolls ? (effects.movesContent ? Motion.snappy : Motion.reduced) : nil, value: value)
                .factumType(spec, for: value, scales: false)
                .lineLimit(1)
                .minimumScaleFactor(0.2)
            if let unit {
                Text(unit)
                    .factumType(.heroUnit.sized(spec.size * 0.34), for: unit, scales: false)
                    .lineLimit(1)
                    .minimumScaleFactor(0.5)
                    .layoutPriority(1)
            }
        }
        .foregroundStyle(Color.factumTextPrimary)
        .accessibilityElement(children: .combine)
    }
}

/// A hero number that turns up from zero like a dial. Shows the final value at once with Reduce Motion.
public struct CountingNumber: View {
    private let value: Double
    private let unit: String?
    private let spec: TypeSpec
    private let format: @Sendable (Double) -> String
    @State private var shown: Double = 0
    @FactumEffects private var effects

    /// "1 m" has nothing to dial through, so it rolls in instead of sitting on zero.
    private var isTiny: Bool { value > 0 && value < 10 && format(0.5) == format(0) }

    public init(
        value: Double,
        unit: String? = nil,
        spec: TypeSpec = .hero,
        format: @escaping @Sendable (Double) -> String
    ) {
        self.value = value
        self.unit = unit
        self.spec = spec
        self.format = format
    }

    public var body: some View {
        CountingBody(value: effects.countsUp ? shown : value, unit: unit, spec: spec, format: format, rolls: isTiny)
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(Text(verbatim: [format(value), unit].compactMap(\.self).joined(separator: " ")))
            .onChange(of: value, initial: true) { _, new in
                // Fast at first, then settling onto the last digits.
                withAnimation(
                    .timingCurve(0.2, 0.6, 0.1, 1, duration: isTiny ? Motion.countUpDuration : Motion.dialDuration)
                ) { shown = new }
            }
    }
}

private struct CountingBody: View, Animatable {
    var value: Double
    let unit: String?
    let spec: TypeSpec
    let format: @Sendable (Double) -> String
    let rolls: Bool

    nonisolated var animatableData: Double {
        get { value }
        set { value = newValue }
    }

    var body: some View {
        // The dial supplies the motion: rolling each of its frames as well would smear the digits.
        HeroNumber(format(value), unit: unit, spec: spec, rolls: rolls)
    }
}

#Preview("Headline") {
    VStack(alignment: .leading, spacing: 16) {
        HeroNumber("5.2", unit: "km", spec: .heroDaily)
        LimeHeadline("You almost circled the Colosseum ten times.", highlight: "ten times.")
        DetailText("5.2 km on foot today")
    }
    .padding(Metrics.textMargin)
    .background(Color.factumInk)
}
#endif
