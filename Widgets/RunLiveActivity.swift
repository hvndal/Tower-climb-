import ActivityKit
import FactumCore
import FactumDesign
import FactumSystem
import SwiftUI
import WidgetKit

/// Placeholder. The widgets owner replaces this.
struct RunLiveActivity: Widget {
    var body: some WidgetConfiguration {
        ActivityConfiguration(for: RunActivityAttributes.self) { context in
            Text(distance(context.state.metres))
                .font(.title.weight(.bold))
                .foregroundStyle(Color.factumTextPrimary)
                .padding()
                .activityBackgroundTint(Color.factumInk)
        } dynamicIsland: { context in
            DynamicIsland {
                DynamicIslandExpandedRegion(.center) {
                    Text(distance(context.state.metres))
                }
            } compactLeading: {
                Image(systemName: "figure.run")
            } compactTrailing: {
                Text(distance(context.state.metres))
            } minimal: {
                Image(systemName: "figure.run")
            }
        }
    }
}

// A free function, so the configuration closures can call it from any isolation.
private func distance(_ metres: Double) -> String {
    Measurement(value: metres, unit: UnitLength.meters).formatted(.measurement(width: .abbreviated, usage: .road))
}
