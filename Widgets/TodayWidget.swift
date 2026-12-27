import FactumCore
import FactumDesign
import SwiftUI
import WidgetKit

struct TodayEntry: TimelineEntry {
    let date: Date
    let content: TodayContent
    /// From the last stored summary, whatever its day. Nil when nothing was ever stored.
    let isPro: Bool?
    let isPreview: Bool
    /// Lets a Smart Stack bring the widget to the front once there is a sentence to read.
    let relevance: TimelineEntryRelevance?
}

/// Reads only what the app stored. The app reloads the timeline whenever that changes, so the only
/// change the widget has to plan for itself is midnight.
struct TodayProvider: TimelineProvider {
    func placeholder(in context: Context) -> TodayEntry {
        sample(at: Date())
    }

    func getSnapshot(in context: Context, completion: @escaping @Sendable (TodayEntry) -> Void) {
        let now = Date()
        let stored = entry(at: now, until: nextMidnight(after: now), isPreview: context.isPreview)
        completion(context.isPreview && stored.content.summary == nil ? sample(at: now) : stored)
    }

    func getTimeline(in context: Context, completion: @escaping @Sendable (Timeline<TodayEntry>) -> Void) {
        let now = Date()
        let midnight = nextMidnight(after: now)
        let entries = [
            entry(at: now, until: midnight),
            entry(at: midnight, until: nextMidnight(after: midnight)),
        ]
        completion(Timeline(entries: entries, policy: .after(midnight)))
    }

    private func nextMidnight(after date: Date) -> Date {
        let calendar = Calendar.current
        let start = calendar.startOfDay(for: date)
        return calendar.date(byAdding: .day, value: 1, to: start) ?? date.addingTimeInterval(86_400)
    }

    private func entry(at date: Date, until end: Date, isPreview: Bool = false) -> TodayEntry {
        let shared = SharedStore()
        let content = TodayContent.load(shared: shared, now: date)
        let score: Float = content.headline != nil ? 50 : content.summary != nil ? 10 : 0
        return TodayEntry(
            date: date, content: content, isPro: shared.todaySummary?.isPro, isPreview: isPreview,
            relevance: TimelineEntryRelevance(score: score, duration: end.timeIntervalSince(date)))
    }

    /// The example day, for the widget gallery and the placeholder.
    private func sample(at date: Date) -> TodayEntry {
        let comparison = ExampleData.colosseumLap
        let summary = TodaySummary(
            day: DayStamp(date: date, timeZone: .current), metres: ExampleData.daySnapshot().headlineMetres,
            itemID: comparison.id, verdict: Verdict(kind: .almost, count: 10), photoID: comparison.photoID,
            isExample: true, updatedAt: date, hidesNumbersOnLockScreen: false)
        let content = TodayContent(
            summary: summary, headline: TodayContent.headline(for: summary),
            distance: FactumFormat.distance(summary.metres))
        return TodayEntry(date: date, content: content, isPro: nil, isPreview: true, relevance: nil)
    }
}

/// Today's sentence: small and medium on the Home Screen and in Smart Stacks, circular,
/// rectangular and inline on the Lock Screen.
struct TodayWidget: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: "tech.mander.factum.today", provider: TodayProvider()) { entry in
            TodayWidgetView(entry: entry)
        }
        .configurationDisplayName(Text("widget.today.name"))
        .description(Text("widget.today.description"))
        .supportedFamilies([
            .systemSmall, .systemMedium, .accessoryCircular, .accessoryRectangular, .accessoryInline,
        ])
    }
}
