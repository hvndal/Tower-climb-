import FactumCore
import FactumDesign
import SwiftUI

/// The run while another tab is showing, for `tabViewBottomAccessory`, like Now Playing in Music.
/// The root view shows it only when `model.run.isActive` and Go is not the selected tab.
struct GoRunAccessory: View {
    /// Selects the Go tab.
    let open: () -> Void

    @Environment(AppModel.self) private var model
    @FactumEffects private var effects

    init(open: @escaping () -> Void) {
        self.open = open
    }

    var body: some View {
        if let state = model.run.state, model.run.isActive {
            HStack(spacing: 8) {
                Button(action: open) {
                    HStack(spacing: 10) {
                        Image(systemName: state.activity == .walk ? "figure.walk" : "figure.run")
                            .accessibilityHidden(true)
                        VStack(alignment: .leading, spacing: 0) {
                            Text(FactumFormat.distance(state.metres, units: model.settings.units))
                                .font(.subheadline.weight(.bold))
                                .monospacedDigit()
                            if let line = line(state) {
                                Text(line)
                                    .font(.caption)
                                    .lineLimit(1)
                            }
                        }
                        Spacer(minLength: 0)
                    }
                    .frame(maxWidth: .infinity, minHeight: Metrics.minimumHitTarget)
                    .contentShape(.rect)
                }
                .buttonStyle(FactumPressStyle())
                .accessibilityHint(Text(L10n.string("go.accessory.open")))

                let paused = state.phase == .paused
                Button {
                    Task {
                        if paused { await model.run.resume() } else { await model.run.pause() }
                    }
                } label: {
                    Image(systemName: paused ? "play.fill" : "pause.fill")
                        .contentTransition(effects.movesContent ? .symbolEffect(.replace) : .opacity)
                        .animation(Motion.snappy, value: paused)
                        .frame(width: Metrics.minimumHitTarget, height: Metrics.minimumHitTarget)
                        .contentShape(.rect)
                }
                .buttonStyle(FactumPressStyle())
                .accessibilityLabel(Text(L10n.string(paused ? "go.resume" : "go.pause")))
            }
            .foregroundStyle(Color.factumTextPrimary)
            .padding(.horizontal, 16)
            .dynamicTypeSize(...DynamicTypeSize.xxxLarge)
        }
    }

    private func line(_ state: RunState) -> String? {
        if state.phase == .paused { return L10n.string("go.paused") }
        guard let next = state.next, let remaining = state.remainingMetres else { return nil }
        if GoLogic.isSoClose(remaining: remaining) {
            return L10n.string(
                "go.accessory.soClose", FactumFormat.countdown(remaining, units: model.settings.units),
                GoText.name(next.featID))
        }
        return GoText.next(next.featID, inMetres: remaining, units: model.settings.units)
    }
}
