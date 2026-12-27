import FactumCore
import FactumDesign
import SwiftUI
import WidgetKit

struct ComplicationEntry: TimelineEntry {
    let date: Date
    let state: ComplicationState
    var relevance: TimelineEntryRelevance?
}

struct ComplicationProvider: TimelineProvider {
    func placeholder(in context: Context) -> ComplicationEntry {
        ComplicationEntry(date: Date(), state: .waiting)
    }

    func getSnapshot(in context: Context, completion: @escaping @Sendable (ComplicationEntry) -> Void) {
        completion(ComplicationEntry(date: Date(), state: context.isPreview ? Self.sample() : Self.current(at: Date())))
    }

    func getTimeline(in context: Context, completion: @escaping @Sendable (Timeline<ComplicationEntry>) -> Void) {
        let now = Date()
        let calendar = Calendar.current
        let startOfDay = calendar.startOfDay(for: now)
        let midnight = calendar.date(byAdding: .day, value: 1, to: startOfDay) ?? now.addingTimeInterval(86_400)
        let state = Self.current(at: now)
        let score = state.relevance(hour: calendar.component(.hour, from: now))
        let entries = [
            ComplicationEntry(
                date: now, state: state,
                relevance: TimelineEntryRelevance(score: score, duration: midnight.timeIntervalSince(now))),
            // Yesterday's distance never stays on the face.
            ComplicationEntry(date: midnight, state: state.atMidnight),
        ]
        // The app reloads when the numbers change. This is the fallback.
        completion(Timeline(entries: entries, policy: .after(min(now.addingTimeInterval(60 * 60), midnight))))
    }

    private static func current(at now: Date) -> ComplicationState {
        let shared = SharedStore()
        return ComplicationState.make(stored: shared.todaySummary, content: TodayContent.load(shared: shared, now: now))
    }

    /// For the gallery: the day of the design.
    private static func sample() -> ComplicationState {
        let summary = TodaySummary(
            day: DayStamp(year: 2026, month: 1, day: 1), metres: 5200, itemID: "colosseum_lap",
            verdict: Verdict(kind: .almost, count: 10), updatedAt: Date(timeIntervalSinceReferenceDate: 0))
        return .day(
            distance: FactumFormat.distance(5200), headline: TodayContent.headline(for: summary), isExample: false,
            hidesNumbers: false)
    }
}

struct ComplicationView: View {
    let state: ComplicationState
    @Environment(\.widgetFamily) private var family
    @Environment(\.widgetRenderingMode) private var renderingMode

    var body: some View {
        content
            .containerBackground(for: .widget) {
                if family == .accessoryRectangular {
                    LinearGradient(colors: [.factumDeepTeal, .factumInk], startPoint: .top, endPoint: .bottom)
                } else {
                    Color.clear
                }
            }
    }

    @ViewBuilder
    private var content: some View {
        switch family {
        case .accessoryCircular: circular
        case .accessoryCorner: corner
        case .accessoryInline: inline
        default: rectangular
        }
    }

    /// The day's numbers, unless it is the example day: small shapes have no room to say so.
    private var real: (distance: String, headline: String?, hidesNumbers: Bool)? {
        guard case .day(let distance, let headline, false, let hides) = state else { return nil }
        return (distance, headline, hides)
    }

    private var mark: some View {
        FactumLogo(.oneColour)
            .widgetAccentable()
    }

    private func today(_ distance: String) -> String {
        L10n.string("watch.complication.today", distance)
    }

    @ViewBuilder
    private var circular: some View {
        if let real {
            ZStack {
                AccessoryWidgetBackground()
                Text(real.distance)
                    .font(.system(.headline, design: .rounded))
                    .multilineTextAlignment(.center)
                    .lineLimit(2)
                    .minimumScaleFactor(0.6)
                    .padding(3)
                    .privacySensitive(real.hidesNumbers)
            }
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(Text(today(real.distance)))
            .widgetLabel {
                if let headline = real.headline {
                    Text(headline)
                        .privacySensitive(real.hidesNumbers)
                }
            }
        } else {
            ZStack {
                AccessoryWidgetBackground()
                mark.padding(9)
            }
        }
    }

    @ViewBuilder
    private var corner: some View {
        if let real {
            mark
                .padding(4)
                .widgetLabel {
                    Text(today(real.distance))
                        .privacySensitive(real.hidesNumbers)
                }
        } else {
            mark.padding(4)
        }
    }

    @ViewBuilder
    private var inline: some View {
        if let real {
            Text(today(real.distance))
                .privacySensitive(real.hidesNumbers)
        } else {
            Text(verbatim: "Factum")
        }
    }

    @ViewBuilder
    private var rectangular: some View {
        switch state {
        case .day(let distance, let headline, let isExample, let hidesNumbers):
            VStack(alignment: .leading, spacing: 2) {
                if isExample {
                    Text(L10n.string("watch.today.example"))
                        .font(.caption2)
                }
                Text(headline ?? L10n.string("watch.complication.noComparison"))
                    .font(.headline)
                    .lineLimit(isExample ? 2 : 3)
                    .minimumScaleFactor(0.6)
                    .privacySensitive(hidesNumbers)
                Text(today(distance))
                    .font(.caption)
                    .foregroundStyle(renderingMode == .fullColor ? Color.factumLime : Color.primary)
                    .widgetAccentable()
                    .lineLimit(1)
                    .privacySensitive(hidesNumbers)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        case .locked:
            note(L10n.string("watch.complication.pro"))
        case .waiting:
            note(L10n.string("watch.complication.open"))
        }
    }

    private func note(_ text: String) -> some View {
        HStack(spacing: 8) {
            mark.frame(width: 28, height: 28)
            Text(text)
                .font(.caption)
                .lineLimit(3)
                .minimumScaleFactor(0.7)
            Spacer(minLength: 0)
        }
    }
}

struct TodayComplication: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: "tech.mander.factum.complication.today", provider: ComplicationProvider()) { entry in
            ComplicationView(state: entry.state)
        }
        .configurationDisplayName(Text(L10n.string("watch.complication.name")))
        .description(Text(L10n.string("watch.complication.description")))
        .supportedFamilies([.accessoryCircular, .accessoryRectangular, .accessoryInline, .accessoryCorner])
    }
}

@main
struct FactumWatchWidgetsBundle: WidgetBundle {
    var body: some Widget {
        TodayComplication()
    }
}
