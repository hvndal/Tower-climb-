import FactumCore
import FactumDesign
import Foundation
import SwiftUI
import WatchKit

extension WatchHandoff {
    /// Fills the activity the iPhone picks up. Handoff also needs both apps to be signed by the
    /// same team.
    func describe(_ activity: NSUserActivity) {
        activity.title = L10n.string("watch.handoff.title")
        activity.userInfo = userInfo
        activity.requiredUserInfoKeys = Set(userInfo.keys)
        activity.isEligibleForHandoff = true
    }
}

/// "Open Factum on your iPhone": the Watch cannot bring the iPhone app to the front by itself.
struct WatchHandoffView: View {
    let handoff: WatchHandoff

    var body: some View {
        ScrollView {
            VStack(spacing: 8) {
                Image(systemName: "iphone")
                    .font(.title)
                    .foregroundStyle(Color.factumLime)
                    .accessibilityHidden(true)
                Text(L10n.string("watch.handoff.title"))
                    .font(.headline)
                Text(L10n.string("watch.handoff.share"))
                    .font(.footnote)
                    .foregroundStyle(Color.factumTextDetail)
            }
            .multilineTextAlignment(.center)
            .frame(maxWidth: .infinity)
        }
        // Offered only while this is on screen: the person asked for it.
        .userActivity(WatchHandoff.activityType) { handoff.describe($0) }
    }
}

/// Go on the wrist is part of Factum Pro. Nothing is sold here: the iPhone has the prices, and a
/// subscription bought there counts on the Watch too.
struct WatchProView: View {
    @Environment(AppModel.self) private var model
    @Environment(\.dismiss) private var dismiss
    @State private var offersHandoff = false
    @State private var isRestoring = false
    @State private var message: String?

    var body: some View {
        ScrollView {
            VStack(spacing: 8) {
                ShareTile(side: 36)
                Text(L10n.string("watch.pro.title"))
                    .font(.headline)
                Text(L10n.string("watch.pro.body"))
                    .font(.footnote)
                Button(L10n.string("watch.pro.open")) { offersHandoff = true }
                    .buttonStyle(.factumLime)
                if offersHandoff {
                    Text(L10n.string("watch.handoff.title"))
                        .font(.footnote.weight(.semibold))
                }
                Button(L10n.string("watch.pro.restore")) {
                    Task { await restore() }
                }
                .buttonStyle(.factumGlassSecondary)
                .factumBusy(isRestoring)
                .disabled(isRestoring)
                if let message {
                    Text(message)
                        .font(.footnote)
                        .foregroundStyle(Color.factumTextDetail)
                        .transition(.opacity)
                }
            }
            .multilineTextAlignment(.center)
            .frame(maxWidth: .infinity)
            .animation(Motion.fade, value: message)
        }
        .userActivity(WatchHandoff.activityType, isActive: offersHandoff) { WatchHandoff.pro.describe($0) }
    }

    private func restore() async {
        isRestoring = true
        message = nil
        let reached = await model.restorePurchases()
        // Writes the new plan where the complications read it.
        await model.loadToday()
        isRestoring = false
        if model.isAllowed(.watchApp) {
            // Played straight away: the sheet is about to go.
            WKInterfaceDevice.current().play(.success)
            dismiss()
        } else {
            message = reached ? L10n.string("watch.pro.none") : L10n.string("watch.pro.unreachable")
            WKInterfaceDevice.current().play(.failure)
        }
    }
}
