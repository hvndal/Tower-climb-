import FactumContent
import FactumCore
import FactumDesign
import SwiftUI

/// How to keep today's sentence on the Home Screen and Lock Screen. iOS does not let an app place a
/// widget itself, so this shows what it looks like and the taps that add it.
struct WidgetGuideView: View {
    @Environment(AppModel.self) private var model
    @Environment(\.dismiss) private var dismiss
    @ScaledMetric(relativeTo: .footnote) private var badge = 24.0

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 24) {
                    preview
                        .frame(maxWidth: .infinity)
                        .factumAppear(0)
                    Text(L10n.string("widgetguide.intro"))
                        .font(.body)
                        .foregroundStyle(Color.factumTextPrimary)
                        .factumAppear(1)
                    steps(title: "widgetguide.home.title", keys: ["widgetguide.home.1", "widgetguide.home.2", "widgetguide.home.3"])
                        .factumAppear(2)
                    steps(title: "widgetguide.lock.title", keys: ["widgetguide.lock.1", "widgetguide.lock.2", "widgetguide.lock.3"])
                        .factumAppear(3)
                    if !model.isPro {
                        Text(L10n.string("widgetguide.note"))
                            .font(.footnote)
                            .foregroundStyle(Color.factumTextSecondary)
                    }
                }
                .padding(Metrics.textMargin)
            }
            .background(Color.factumInk)
            .navigationTitle(L10n.string("widgetguide.title"))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button(role: .close) { dismiss() }
                }
            }
        }
        .preferredColorScheme(.dark)
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("widgetguide")
    }

    private var example: String {
        let lap = ExampleData.colosseumLap
        let result = FactumCore.ComparisonResult(
            comparison: lap, verdict: Verdict(kind: .almost, count: 10), covered: LengthRange(personMetres: 5200))
        return ComparisonText.sentence(for: result, comparison: lap) ?? ""
    }

    /// A small widget with the example sentence, at about the size it has on the Home Screen.
    private var preview: some View {
        ZStack(alignment: .bottomLeading) {
            CollectionPhoto(photo: ExampleData.colosseumLap.photoID.flatMap { model.photos?.photo($0) })
            LinearGradient(colors: [.clear, Color.factumInk.opacity(0.9)], startPoint: .center, endPoint: .bottom)
            Text(example)
                .font(.footnote.weight(.bold))
                .foregroundStyle(Color.factumTextPrimary)
                .padding(14)
                .minimumScaleFactor(0.7)
        }
        .frame(width: 170, height: 170)
        .clipShape(RoundedRectangle(cornerRadius: 30, style: .continuous))
        .dynamicTypeSize(...DynamicTypeSize.large)
        .accessibilityHidden(true)
    }

    private func steps(title: String, keys: [String]) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            Text(L10n.string(title))
                .font(.headline)
                .foregroundStyle(Color.factumTextPrimary)
                .accessibilityAddTraits(.isHeader)
            ForEach(Array(keys.enumerated()), id: \.offset) { index, key in
                HStack(alignment: .firstTextBaseline, spacing: 12) {
                    Text((index + 1).formatted())
                        .font(.footnote.weight(.bold))
                        .foregroundStyle(Color.factumTextOnLime)
                        .frame(width: badge, height: badge)
                        .background(Color.factumLime, in: .circle)
                    Text(L10n.string(key))
                        .font(.body)
                        .foregroundStyle(Color.factumTextSecondary)
                }
                .accessibilityElement(children: .combine)
            }
        }
    }
}
