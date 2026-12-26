import FactumCore
import Foundation

/// Numbers and distances for the screen, from the system formatters and the person's units choice.
/// A person's value is always rounded down. Extension safe.
enum FactumFormat {
    static func usesMiles(_ units: UnitsPreference, locale: Locale = .current) -> Bool {
        switch units {
        case .metric: false
        case .imperial: true
        case .automatic: locale.measurementSystem == .us || locale.measurementSystem == .uk
        }
    }

    /// "5.2 km" or "3.2 mi". Under 1 km (or 0.1 mi) it is "400 m" or "300 ft".
    static func distance(_ metres: Double, units: UnitsPreference = .automatic, locale: Locale = .current) -> String {
        let value = max(0, metres)
        if usesMiles(units, locale: locale) {
            let miles = value / 1609.344
            return miles < 0.1
                ? measure(value / 0.3048, UnitLength.feet, fraction: 0, locale: locale)
                : measure(miles, UnitLength.miles, fraction: 1, locale: locale)
        }
        return value < 1000
            ? measure(value, UnitLength.meters, fraction: 0, locale: locale)
            : measure(value / 1000, UnitLength.kilometers, fraction: 1, locale: locale)
    }

    /// A countdown such as "240 m to go": whole metres or feet, rounded up so it never says zero early.
    /// `spoken` writes the unit in full, for speech and VoiceOver.
    static func countdown(
        _ metres: Double, units: UnitsPreference = .automatic, locale: Locale = .current, spoken: Bool = false
    ) -> String {
        let value = max(0, metres)
        return usesMiles(units, locale: locale)
            ? measure((value / 0.3048).rounded(.up), UnitLength.feet, fraction: 0, locale: locale, spoken: spoken)
            : measure(value.rounded(.up), UnitLength.meters, fraction: 0, locale: locale, spoken: spoken)
    }

    /// A height: "48 m" or "159 ft". By itself only the US gets feet: the UK drives in miles and
    /// measures buildings in metres.
    static func height(_ metres: Double, units: UnitsPreference = .automatic, locale: Locale = .current) -> String {
        let value = max(0, metres)
        let usesFeet = units == .imperial || (units == .automatic && locale.measurementSystem == .us)
        return usesFeet
            ? measure(value / 0.3048, UnitLength.feet, fraction: 0, locale: locale)
            : measure(value, UnitLength.meters, fraction: 0, locale: locale)
    }

    static func count(_ value: Int, locale: Locale = .current) -> String {
        value.formatted(.number.locale(locale))
    }

    /// "32:05" or "1:02:05".
    static func duration(_ seconds: TimeInterval) -> String {
        let total = max(0, Int(seconds))
        let duration = Duration.seconds(total)
        return total >= 3600
            ? duration.formatted(.time(pattern: .hourMinuteSecond))
            : duration.formatted(.time(pattern: .minuteSecond))
    }

    /// Time per kilometre or per mile, or nil when there is none yet.
    static func pace(secondsPerKilometre: Double?, units: UnitsPreference = .automatic, locale: Locale = .current) -> String? {
        guard let secondsPerKilometre, secondsPerKilometre.isFinite, secondsPerKilometre > 0 else { return nil }
        return duration(secondsPerKilometre * (usesMiles(units, locale: locale) ? 1.609344 : 1))
    }

    /// The content stores "August 2026" or "2025": the month is written again in the person's language.
    static func monthAndYear(stored: String, locale: Locale = .current) -> String {
        let parts = stored.split(separator: " ")
        let months = [
            "january", "february", "march", "april", "may", "june", "july", "august", "september", "october",
            "november", "december",
        ]
        guard parts.count == 2, let month = months.firstIndex(of: parts[0].lowercased()), let year = Int(parts[1])
        else { return stored }
        let date = DayStamp(year: year, month: month + 1, day: 15).startDate(timeZone: .gmt)
        var style = Date.FormatStyle.dateTime.month(.wide).year().locale(locale)
        style.timeZone = .gmt
        return date.formatted(style)
    }

    private static func measure(
        _ value: Double, _ unit: UnitLength, fraction: Int, locale: Locale, spoken: Bool = false
    ) -> String {
        #if canImport(Darwin)
        let number = FloatingPointFormatStyle<Double>(locale: locale)
            .precision(.fractionLength(0...fraction))
            .rounded(rule: .down)
        // Japanese and Korean put no space between the number and the unit.
        let language = locale.language.languageCode?.identifier
        let short: Measurement<UnitLength>.FormatStyle.UnitWidth = language == "ja" || language == "ko" ? .narrow : .abbreviated
        let width = spoken ? .wide : short
        return Measurement(value: value, unit: unit)
            .formatted(.measurement(width: width, usage: .asProvided, numberFormatStyle: number).locale(locale))
        #else
        // Only for building and testing the model away from Apple platforms.
        let scale = fraction == 0 ? 1.0 : 10.0
        let rounded = (value * scale + 1e-9).rounded(.down) / scale
        let text = rounded == rounded.rounded() ? String(Int(rounded)) : String(rounded)
        return "\(text) \(unit.symbol)"
        #endif
    }
}
