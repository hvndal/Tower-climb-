import FactumCore
import FactumDesign
import SwiftUI

/// Below the fold of Today, reached by swiping up: a sentence or two about the landmark, where the
/// figure comes from and how sure it is.
struct TodayStory: View {
    let result: ComparisonResult
    let openDay: () -> Void
    @Environment(AppModel.self) private var model
    @State private var showsWidgetGuide = false

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            Text(L10n.string("today.story.title"))
                .font(.title2.weight(.bold))
                .foregroundStyle(Color.factumTextPrimary)
                .accessibilityAddTraits(.isHeader)
            Text(truthLabel)
                .font(.footnote.weight(.semibold))
                .foregroundStyle(Color.factumTextPrimary)
                .padding(.horizontal, 12)
                .padding(.vertical, 6)
                .overlay(Capsule().stroke(Color.factumTextTertiary, lineWidth: 1))
            if !detail.isEmpty {
                DetailText(detail)
            }
            if let asOf = model.catalog.comparison(id: result.comparisonID)?.asOf {
                DetailText(L10n.string("today.story.asof", FactumFormat.monthAndYear(stored: asOf)), size: 15)
            }
            if let url = URL(string: result.sizeSource), let host = url.host(), url.scheme?.hasPrefix("http") == true {
                Link(destination: url) {
                    Label(L10n.string("today.story.source", host), systemImage: "arrow.up.right.square")
                        .multilineTextAlignment(.leading)
                        .frame(minHeight: Metrics.minimumHitTarget)
                }
                .font(.body.weight(.semibold))
                .foregroundStyle(Color.factumTextPrimary)
            }
            Button(action: openDay) {
                Text(L10n.string("today.story.openday"))
            }
            .buttonStyle(.factumGlassSecondary)
            .padding(.top, 8)
            Button {
                showsWidgetGuide = true
                // Found it on their own, so it is not offered again.
                UserDefaults.standard.set(true, forKey: "factum.widgetOffered")
            } label: {
                Label(L10n.string("widgetguide.row"), systemImage: "plus.square.on.square")
            }
            .buttonStyle(.factumGlassSecondary)
            .accessibilityIdentifier("today.addWidget")
        }
        .sheet(isPresented: $showsWidgetGuide) { WidgetGuideView() }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.horizontal, Metrics.textMargin)
        .padding(.vertical, 40)
    }

    private var truthLabel: String {
        switch result.truth {
        case .recorded: L10n.string("today.truth.recorded")
        case .disputed: L10n.string("today.truth.disputed")
        case .legend: L10n.string("today.truth.legend")
        }
    }

    /// The catalog's line, or in English the source line when the catalog has none.
    private var detail: String {
        let key = ComparisonKeys.detail(result.comparisonID)
        let text = L10n.string(key)
        guard text == key else { return text }
        let isEnglish = (Bundle.main.preferredLocalizations.first ?? "en").hasPrefix("en")
        return isEnglish ? model.catalog.comparison(id: result.comparisonID)?.detail ?? "" : ""
    }
}
