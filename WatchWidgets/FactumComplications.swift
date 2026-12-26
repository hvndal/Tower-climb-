import FactumCore
import SwiftUI
import WidgetKit

struct ComplicationEntry: TimelineEntry {
    let date: Date
    let summary: TodaySummary?
}

struct ComplicationProvider: TimelineProvider {
    func placeholder(in context: Context) -> ComplicationEntry {
        ComplicationEntry(date: Date(), summary: nil)
    }

    func getSnapshot(in context: Context, completion: @escaping @Sendable (ComplicationEntry) -> Void) {
        completion(ComplicationEntry(date: Date(), summary: SharedStore().todaySummary))
    }

    func getTimeline(in context: Context, completion: @escaping @Sendable (Timeline<ComplicationEntry>) -> Void) {
        let now = Date()
        let entry = ComplicationEntry(date: now, summary: SharedStore().todaySummary)
        completion(Timeline(entries: [entry], policy: .after(now.addingTimeInterval(30 * 60))))
    }
}

/// Placeholder. The Watch owner replaces this.
struct TodayComplication: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: "app.factum.complication.today", provider: ComplicationProvider()) { _ in
            Image(systemName: "figure.run")
                .containerBackground(.clear, for: .widget)
        }
        .configurationDisplayName(Text("widget.today.name"))
        .description(Text("widget.today.description"))
        .supportedFamilies([.accessoryCircular, .accessoryRectangular, .accessoryInline, .accessoryCorner])
    }
}

@main
struct FactumWatchWidgetsBundle: WidgetBundle {
    var body: some Widget {
        TodayComplication()
    }
}
