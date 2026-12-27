import FactumCore
import FactumDesign
import SwiftUI

/// Go: start a run or a walk, recorded by the Watch with its own workout and GPS.
struct WatchGoPage: View {
    @Environment(AppModel.self) private var model
    @State private var showsPro = false
    /// The kind of run being started.
    @State private var starting: RunActivity?

    var body: some View {
        WatchCardScroll {
            LimeHeadline(L10n.string("watch.go.title"), spec: .cardHeadline.sized(22))
            Button(L10n.string("watch.go.run")) { start(.run) }
                .buttonStyle(.factumLime)
                .factumBusy(starting == .run)
                .disabled(starting != nil)
            Button(L10n.string("watch.go.walk")) { start(.walk) }
                .buttonStyle(.factumGlassSecondary)
                .factumBusy(starting == .walk)
                .disabled(starting != nil)
            if model.isAllowed(.watchApp) {
                Toggle(L10n.string("watch.go.spoken"), isOn: spokenCountdown)
                    .font(.footnote)
            } else {
                DetailText(L10n.string("watch.go.proCaption"), size: 13)
            }
        }
        .containerBackground(for: .tabView) {
            WatchBackdrop(photo: model.photo(role: "go"))
        }
        .sheet(isPresented: $showsPro) { WatchProView() }
    }

    private var spokenCountdown: Binding<Bool> {
        Binding(
            get: { model.settings.spokenCountdownEnabled },
            set: { isOn in
                Task { await model.updateSettings { $0.spokenCountdownEnabled = isOn } }
            })
    }

    private func start(_ activity: RunActivity) {
        guard model.isAllowed(.watchApp) else {
            showsPro = true
            return
        }
        guard starting == nil else { return }
        starting = activity
        Task {
            // Asks for location the first time.
            await model.startRun(activity: activity)
            starting = nil
        }
    }
}
