import FactumCore
import FactumDesign
import SwiftUI

/// Placeholder. The Today and reveal owner replaces this.
struct TodayView: View {
    @Environment(AppEnvironment.self) private var environment
    @State private var snapshot: ActivitySnapshot?

    var body: some View {
        ZStack {
            Color.factumInk.ignoresSafeArea()
            VStack(alignment: .leading, spacing: 12) {
                if environment.isExample {
                    Text(L10n.string("today.example.label"))
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(Color.factumTextSecondary)
                        .accessibilityIdentifier("today.exampleLabel")
                }
                if let snapshot, snapshot.hasData {
                    Text(distanceText(snapshot.headlineMetres))
                        .font(.system(size: 64, weight: .black))
                        .foregroundStyle(Color.factumTextPrimary)
                        .accessibilityIdentifier("today.distance")
                    if environment.isExample {
                        Text(L10n.string("today.example.headline"))
                            .font(.title.weight(.heavy))
                            .foregroundStyle(Color.factumTextPrimary)
                    }
                } else {
                    Text(L10n.string("today.empty"))
                        .font(.title2.weight(.semibold))
                        .foregroundStyle(Color.factumTextPrimary)
                        .accessibilityIdentifier("today.empty")
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.horizontal, Metrics.textMargin)
        }
        .task(id: environment.today) {
            snapshot = try? await environment.health.snapshot(for: .day(environment.today), calendar: environment.calendar)
        }
    }

    private func distanceText(_ metres: Double) -> String {
        Measurement(value: metres, unit: UnitLength.meters).formatted(.measurement(width: .abbreviated, usage: .road))
    }
}
