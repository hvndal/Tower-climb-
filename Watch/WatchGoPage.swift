import FactumCore
import FactumDesign
import SwiftUI

/// Go: start a run or a walk, recorded by the Watch with its own workout and GPS.
struct WatchGoPage: View {
    @Environment(AppModel.self) private var model
    @State private var showsPro = false
    @State private var isStarting = false

    var body: some View {
        WatchCardScroll {
            LimeHeadline(L10n.string("watch.go.title"), spec: .cardHeadline.sized(22))
            if isStarting {
                ProgressView()
                    .frame(maxWidth: .infinity)
            } else {
                Button(L10n.string("watch.go.run")) { start(.run) }
                    .buttonStyle(.factumLime)
                Button(L10n.string("watch.go.walk")) { start(.walk) }
                    .buttonStyle(.factumGlassSecondary)
            }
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
        guard !isStarting else { return }
        isStarting = true
        Task {
            // Asks for location the first time.
            await model.startRun(activity: activity)
            isStarting = false
        }
    }
}
