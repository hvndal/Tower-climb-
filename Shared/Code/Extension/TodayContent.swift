import FactumContent
import FactumCore
import Foundation

/// What a widget, complication or intent shows for today. It reads only what the app stored, so it
/// is extension safe and cheap.
struct TodayContent {
    /// Nil when there is nothing for today: show the calm empty state.
    var summary: TodaySummary?
    /// The stored sentence, such as "You almost circled the Colosseum ten times.". Nil until the
    /// person has opened today's recap.
    var headline: String?
    /// "5.2 km", in the person's units.
    var distance: String?

    static func load(shared: SharedStore = SharedStore(), now: Date = Date(), calendar: Calendar = .current) -> TodayContent {
        guard let summary = shared.todaySummary else { return TodayContent() }
        let today = DayStamp(date: now, timeZone: calendar.timeZone)
        // The labelled example keeps its own made up date.
        guard summary.isExample || summary.day == today else { return TodayContent() }
        return TodayContent(
            summary: summary,
            headline: headline(for: summary),
            distance: summary.metres > 0
                ? FactumFormat.distance(summary.metres, units: summary.units ?? .automatic) : nil)
    }

    static func headline(for summary: TodaySummary) -> String? {
        guard let id = summary.itemID, let catalog = try? BundledCatalog.load() else { return nil }
        if let comparison = catalog.comparison(id: id) {
            let result = ComparisonResult(
                comparison: comparison, verdict: summary.verdict, covered: LengthRange(personMetres: summary.metres))
            return ComparisonText.sentence(for: result, comparison: comparison)
        }
        return catalog.feat(id: id) == nil ? nil : L10n.string(FeatKeys.headline(id))
    }
}
