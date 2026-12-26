import FactumCore
import FactumDesign
import SwiftUI
import WidgetKit

struct TodayEntry: TimelineEntry {
    let date: Date
    let summary: TodaySummary?
}

struct TodayProvider: TimelineProvider {
    func placeholder(in context: Context) -> TodayEntry {
        TodayEntry(date: Date(), summary: nil)
    }

    func getSnapshot(in context: Context, completion: @escaping @Sendable (TodayEntry) -> Void) {
        completion(TodayEntry(date: Date(), summary: SharedStore().todaySummary))
    }

    func getTimeline(in context: Context, completion: @escaping @Sendable (Timeline<TodayEntry>) -> Void) {
        let now = Date()
        let entry = TodayEntry(date: now, summary: SharedStore().todaySummary)
        completion(Timeline(entries: [entry], policy: .after(now.addingTimeInterval(30 * 60))))
    }
}

/// Placeholder. The widgets owner replaces this.
struct TodayWidget: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: "app.factum.today", provider: TodayProvider()) { entry in
            TodayWidgetView(entry: entry)
                .containerBackground(Color.factumInk, for: .widget)
        }
        .configurationDisplayName(Text("widget.today.name"))
        .description(Text("widget.today.description"))
        .supportedFamilies([.systemSmall, .systemMedium, .accessoryRectangular])
    }
}

private struct TodayWidgetView: View {
    let entry: TodayEntry

    var body: some View {
        if let summary = entry.summary, summary.metres > 0 {
            Text(Measurement(value: summary.metres, unit: UnitLength.meters).formatted(.measurement(width: .abbreviated, usage: .road)))
                .font(.title.weight(.black))
                .foregroundStyle(Color.factumTextPrimary)
        } else {
            Text(L10n.string("widget.today.empty"))
                .font(.footnote)
                .foregroundStyle(Color.factumTextSecondary)
        }
    }
}
