import FactumCore
import FactumDesign
import SwiftUI
import WatchKit

/// The first launch: connect Health, or look at an example day.
struct WatchConnectPage: View {
    @Environment(AppModel.self) private var model

    var body: some View {
        WatchCardScroll {
            FactumLogo(.onDark)
                .frame(height: 24)
            LimeHeadline(
                L10n.string("watch.connect.headline"), highlight: L10n.string("watch.connect.highlight"),
                spec: .cardHeadline.sized(21))
            WatchConnectButton()
            Button(L10n.string("watch.connect.notNow")) {
                Task { await model.showExampleDay() }
            }
            .buttonStyle(.factumGlassSecondary)
        }
        .containerBackground(for: .tabView) {
            WatchBackdrop(photo: model.photo(role: "onboarding"))
        }
    }
}

/// "Connect Apple Health": shows the system's permission sheet.
struct WatchConnectButton: View {
    @Environment(AppModel.self) private var model
    @State private var isConnecting = false
    @State private var failed = false

    var body: some View {
        Button(L10n.string("watch.connect.button")) {
            isConnecting = true
            failed = false
            Task {
                if await model.connectHealth() {
                    await model.completeOnboarding()
                } else {
                    failed = true
                    WKInterfaceDevice.current().play(.failure)
                }
                isConnecting = false
            }
        }
        .buttonStyle(.factumLime)
        .factumBusy(isConnecting)
        .disabled(isConnecting)
        if failed {
            DetailText(L10n.string("watch.connect.failed"), size: 13)
                .transition(.opacity.animation(Motion.fade))
        }
    }
}
