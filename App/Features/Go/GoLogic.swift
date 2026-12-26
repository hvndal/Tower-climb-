import FactumCore
import Foundation

/// The decisions behind the Go screens that need no UI. Foundation and FactumCore only, so they
/// can be run anywhere.
enum GoLogic {
    // MARK: Countdown

    /// The last 300 m before the next feat.
    static func isSoClose(remaining: Double?) -> Bool {
        remaining.map { $0 <= RunRules.soCloseMetres } ?? false
    }

    /// 0 when the countdown starts, 1 at the feat. 0 outside the countdown.
    static func closeness(remaining: Double?) -> Double {
        guard let remaining, isSoClose(remaining: remaining) else { return 0 }
        return clamp(1 - remaining / RunRules.soCloseMetres)
    }

    /// 0...1 for the runner photo: a little for pace, building through the countdown.
    static func speedBlur(secondsPerKilometre: Double?, remaining: Double?, isPaused: Bool) -> Double {
        guard !isPaused, let secondsPerKilometre, secondsPerKilometre > 0 else { return 0 }
        // Nothing at a stroll (1.2 m/s), everything from 4.5 m/s (3:42 per km).
        let pace = clamp((1000 / secondsPerKilometre - 1.2) / 3.3)
        return clamp(pace * 0.45 + closeness(remaining: remaining) * 0.55)
    }

    // MARK: Hits

    /// A hit found when the screen comes back long after it happened is not celebrated.
    static let freshHitSeconds: TimeInterval = 60

    static func isFresh(_ hit: RunHit, elapsed: TimeInterval) -> Bool {
        elapsed - hit.elapsed <= freshHitSeconds
    }

    // MARK: Words

    /// The part of a feat name drawn in lime. English names carry their article ("the Golden Gate
    /// Bridge"), and the design colours only what follows it. Other languages colour the whole name.
    static func highlight(_ name: String, language: String) -> String {
        guard language == "en" || language.hasPrefix("en-") else { return name }
        for article in ["the ", "a ", "an "] where name.lowercased().hasPrefix(article) {
            return String(name.dropFirst(article.count))
        }
        return name
    }

    /// A name standing on its own, on a map pin or in a list: "Golden Gate Bridge".
    static func standaloneName(_ name: String, language: String, locale: Locale) -> String {
        let short = highlight(name, language: language)
        guard let first = short.first else { return short }
        return String(first).uppercased(with: locale) + short.dropFirst()
    }

    /// "One run. five feats." to "One run. Five feats.": number words come in lower case.
    static func capitalizingSentenceStarts(_ text: String, locale: Locale) -> String {
        var result = ""
        var atStart = true
        for character in text {
            if atStart, character.isLetter {
                result += String(character).uppercased(with: locale)
                atStart = false
                continue
            }
            result.append(character)
            if ".!?。！？".contains(character) {
                atStart = true
            } else if !character.isWhitespace, !character.isPunctuation {
                atStart = false
            }
        }
        return result
    }

    /// Splits a formatted quantity ("240 m", "2,5 km", "2.5km") into the number that is set huge
    /// and its unit.
    static func split(quantity: String) -> (number: String, unit: String?) {
        guard let first = quantity.firstIndex(where: \.isNumber),
            let last = quantity.lastIndex(where: \.isNumber)
        else { return (quantity, nil) }
        let number = String(quantity[first...last])
        // Spaces and the invisible direction marks around the number are not part of the unit.
        let padding = CharacterSet.whitespacesAndNewlines.union(.controlCharacters)
        let unit = [String(quantity[..<first]), String(quantity[quantity.index(after: last)...])]
            .map { $0.trimmingCharacters(in: padding) }
            .filter { !$0.isEmpty }
            .joined(separator: " ")
        return (number, unit.isEmpty ? nil : unit)
    }

    // MARK: Target

    /// The longest distance offered as a target.
    static let longestTargetMetres: Double = 100_000

    /// Feats that can be chosen as a target, shortest first.
    static func targetOptions(_ feats: [Feat], wheelchair: Bool) -> [Feat] {
        let metrics: Set<ComparisonMetric> = wheelchair ? [.distance, .wheelchairDistance] : [.distance]
        return feats
            .filter { feat in
                guard let metres = feat.metres else { return false }
                return metres > 0 && metres <= longestTargetMetres && metrics.contains(feat.metric)
                    && feat.windows.contains(.run)
            }
            .sorted { ($0.value, $0.id) < ($1.value, $1.id) }
    }

    private static func clamp(_ value: Double) -> Double { min(max(value, 0), 1) }
}
