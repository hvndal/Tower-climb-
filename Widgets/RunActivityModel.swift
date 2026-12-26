import FactumCore
import Foundation

/// The words of the run's Live Activity, from the numbers in its content state. Pure Swift. It holds
/// no route and no location.
struct RunActivityText: Equatable {
    /// "5.2 km".
    var distance: String
    /// "240 m", only in the last stretch before a feat.
    var countdown: String?
    /// "240 m to the Golden Gate Bridge", "Next: the Golden Gate Bridge, 1.2 km" or "5 feats passed".
    var line: String?
    /// The part of `line` drawn in lime.
    var highlight: String?
    /// 0...1 of the run's distance to the next feat.
    var progress: Double?

    init(
        metres: Double, nextFeatID: String?, remainingMetres: Double?, isSoClose: Bool, hitCount: Int,
        units: UnitsPreference, locale: Locale = .current, bundle: Bundle = .main
    ) {
        distance = FactumFormat.distance(metres, units: units, locale: locale)
        guard let nextFeatID, let remaining = remainingMetres else {
            if hitCount > 0 {
                line = L10n.string("widget.live.passed", hitCount, bundle: bundle, locale: locale)
            }
            return
        }
        let name = L10n.string(FeatKeys.name(nextFeatID), bundle: bundle, locale: locale)
        let total = max(0, metres) + max(0, remaining)
        progress = total > 0 ? min(max(metres / total, 0), 1) : nil
        highlight = name
        if isSoClose {
            let toGo = FactumFormat.countdown(remaining, units: units, locale: locale)
            countdown = toGo
            line = L10n.string("widget.live.togo", toGo, name, bundle: bundle, locale: locale)
        } else {
            line = L10n.string(
                "widget.live.next", name, FactumFormat.distance(remaining, units: units, locale: locale),
                bundle: bundle, locale: locale)
        }
    }
}
