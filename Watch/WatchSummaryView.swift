import FactumCore
import FactumDesign
import FactumRun
import SwiftUI

/// The end of a run: what was hit, never what was missed.
struct WatchSummaryView: View {
    let record: RunRecord
    @Environment(AppModel.self) private var model

    var body: some View {
        let summary = RunSummary(record: record)
        ScrollView {
            VStack(alignment: .leading, spacing: 8) {
                LimeHeadline(title(summary), spec: .cardHeadline.sized(24))
                DetailText(
                    L10n.string(
                        "watch.summary.stats",
                        FactumFormat.distance(summary.metres, units: model.settings.units),
                        FactumFormat.duration(summary.movingSeconds)),
                    size: 14)
                if summary.route.count > 1 {
                    RouteTraceView(summary.route)
                        .frame(height: 90)
                }
                ForEach(Array(summary.hits.enumerated()), id: \.offset) { index, hit in
                    row(hit, isLast: index == summary.hits.count - 1)
                }
                Button(L10n.string("watch.summary.done")) { model.run.dismissSummary() }
                    .buttonStyle(.factumLime)
            }
        }
    }

    /// "One run. Five feats."
    private func title(_ summary: RunSummary) -> String {
        let isWalk = summary.activity == .walk
        guard summary.featCount > 0 else {
            return isWalk ? L10n.string("watch.summary.none.walk") : L10n.string("watch.summary.none.run")
        }
        if summary.featCount == 1 {
            return isWalk ? L10n.string("watch.summary.one.walk") : L10n.string("watch.summary.one.run")
        }
        let pattern = isWalk ? L10n.string("watch.summary.feats.walk") : L10n.string("watch.summary.feats.run")
        let filled = ComparisonText.fill(
            pattern: pattern, count: summary.featCount, shownCount: summary.featCount, countsTimes: false,
            language: Bundle.main.preferredLocalizations.first ?? "en", locale: .current)
        return WatchFigures.sentenceCased(filled)
    }

    private func row(_ hit: RunHit, isLast: Bool) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: 6) {
            Circle()
                .fill(isLast ? Color.factumLime : Color.white)
                .frame(width: 8, height: 8)
                .accessibilityHidden(true)
            Text(WatchFigures.sentenceCased(L10n.string(FeatKeys.name(hit.featID))))
                .font(.footnote.weight(.semibold))
            Spacer(minLength: 0)
            Text(FactumFormat.distance(hit.metres, units: model.settings.units))
                .font(.caption2)
                .foregroundStyle(Color.factumTextDetail)
        }
        .accessibilityElement(children: .combine)
    }
}
