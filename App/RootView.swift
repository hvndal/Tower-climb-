import FactumCore
import FactumDesign
import SwiftUI
import UIKit

enum AppTab: Hashable {
    case today, collection, go
}

/// Where the app is, and what a notification, Siri or the Watch asked it to open.
@MainActor @Observable
final class AppRouter {
    var selection = AppTab.today
    /// Today opens this recap and clears it.
    var recapRequest: RecapType?
    /// Today opens the paywall for this and clears it.
    var paywallRequest: ProFeature?
}

struct RootView: View {
    @Environment(AppModel.self) private var model
    @Environment(\.scenePhase) private var scenePhase
    @State private var router = AppRouter()

    init() {}

    var body: some View {
        Group {
            if !model.isReady {
                Color.factumInk.ignoresSafeArea()
            } else if !model.settings.onboardingDone {
                OnboardingView { router.selection = .today }
            } else {
                MainTabs()
            }
        }
        .environment(router)
        .onChange(of: scenePhase, initial: true) { _, phase in
            Task {
                // Without this, new Health data would not reach Today while the app is open.
                await model.sceneChanged(active: phase == .active)
                if phase == .active { openPendingAction() }
            }
        }
        .onChange(of: model.pendingAction) { openPendingAction() }
        // An App Intent that ran while the app was already in front.
        .onReceive(NotificationCenter.default.publisher(for: .factumPendingAction)) { _ in openPendingAction() }
        // The Watch hands a recap over for sharing, or the person on to the subscription.
        .onContinueUserActivity("app.factum.recap") { activity in
            router.selection = .today
            if activity.userInfo?["type"] as? String == "pro" {
                router.paywallRequest = .watchApp
            } else {
                router.recapRequest = .day
            }
        }
    }

    /// A notification tap or a Siri request, once.
    private func openPendingAction() {
        guard model.isReady, model.settings.onboardingDone, let action = model.consumePendingAction() else { return }
        switch action {
        case .showDay:
            router.selection = .today
            router.recapRequest = .day
        case .showWeek:
            router.selection = .today
            router.recapRequest = .week
        case .startRun:
            router.selection = .go
            Task { await model.startRun(activity: .run) }
        }
    }
}

/// Today, Collection and Go in the system's glass tab bar. Go stands apart at the trailing end:
/// the prominent tab from iOS 27, the separated button that iOS 26 gives the search role.
private struct MainTabs: View {
    @Environment(AppModel.self) private var model
    @Environment(AppRouter.self) private var router

    var body: some View {
        @Bindable var bindable = router
        TabView(selection: $bindable.selection) {
            Tab(L10n.string("tab.today"), systemImage: "sun.max", value: AppTab.today) {
                TodayView()
            }
            .accessibilityIdentifier("tab.today")
            Tab(L10n.string("tab.collection"), systemImage: "square.stack", value: AppTab.collection) {
                CollectionView()
            }
            .accessibilityIdentifier("tab.collection")
            Tab(value: AppTab.go, role: goRole) {
                // During a run Go takes over the bar with its own controls, and offers this way out.
                GoView()
                    .environment(\.goMinimize, GoMinimize(action: { [router] in router.selection = .today }))
            } label: {
                Label {
                    Text(L10n.string("tab.go"))
                } icon: {
                    Image(uiImage: GoTabIcon.image).renderingMode(.original)
                }
            }
            .accessibilityIdentifier("tab.go")
        }
        .tint(.factumLime)
        .tabBarMinimizeBehavior(.onScrollDown)
        .modifier(RunAccessory(isActive: model.run.isActive && router.selection != .go) { router.selection = .go })
        // A run that was recovered, or that ended while another tab showed, is on the Go tab.
        .onChange(of: model.run.isActive, initial: true) { _, isActive in
            if isActive { router.selection = .go }
        }
        .onChange(of: model.run.finished?.id) { _, id in
            if id != nil { router.selection = .go }
        }
    }

    private var goRole: TabRole {
        if #available(iOS 27.0, *) { return .prominent }
        return .search
    }
}

/// The run on the other tabs, like Now Playing in Music.
private struct RunAccessory: ViewModifier {
    let isActive: Bool
    let open: () -> Void

    func body(content: Content) -> some View {
        if #available(iOS 26.1, *) {
            content.tabViewBottomAccessory(isEnabled: isActive) { GoRunAccessory(open: open) }
        } else {
            // iOS 26.0 cannot switch the accessory off, so it floats over the bar there instead.
            content.overlay(alignment: .bottom) {
                if isActive {
                    GoRunAccessory(open: open)
                        .padding(.vertical, 4)
                        .factumGlass(in: Capsule())
                        .padding(.horizontal, Metrics.buttonMargin)
                        .padding(.bottom, 64)
                }
            }
        }
    }
}

/// The solid lime Go button inside the glass bar. An original image, so it keeps its two colours
/// whatever the bar does with tints.
@MainActor
private enum GoTabIcon {
    static let image: UIImage = {
        let size = CGSize(width: 30, height: 30)
        return UIGraphicsImageRenderer(size: size).image { context in
            UIColor(Color.factumLime).setFill()
            context.cgContext.fillEllipse(in: CGRect(origin: .zero, size: size))
            let configuration = UIImage.SymbolConfiguration(pointSize: 16, weight: .bold)
            if let runner = UIImage(systemName: "figure.run", withConfiguration: configuration)?
                .withTintColor(UIColor(Color.factumTextOnLime), renderingMode: .alwaysOriginal) {
                runner.draw(at: CGPoint(
                    x: (size.width - runner.size.width) / 2, y: (size.height - runner.size.height) / 2))
            }
        }
        .withRenderingMode(.alwaysOriginal)
    }()
}
