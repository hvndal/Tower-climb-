import FactumCore
import FactumDesign
import StoreKit
import SwiftUI
import UIKit

enum AppTab: Hashable {
    case today, collection, go
}

/// Where the app is, and what a notification, Siri, a link or the Watch asked it to open.
@MainActor @Observable
final class AppRouter {
    var selection = AppTab.today
    /// Today opens this recap and clears it.
    var recapRequest: RecapType?
    /// Today opens the paywall for this and clears it.
    var paywallRequest: ProFeature?
    /// A `factum://` link waiting for the app to be loaded and onboarding to be over.
    var pendingLink: DeepLink?
}

struct RootView: View {
    @Environment(AppModel.self) private var model
    @Environment(\.scenePhase) private var scenePhase
    @Environment(\.purchase) private var purchaseAction
    @State private var router = AppRouter()
    @State private var purchaseMessage: String?

    /// Everything that decides whether a promoted purchase can go ahead.
    private struct PromotedGate: Equatable {
        var plan: ProPlan?
        var isClear: Bool
    }

    private var promotedGate: PromotedGate {
        PromotedGate(
            plan: model.promotedPlan,
            isClear: scenePhase == .active && model.isReady && model.settings.onboardingDone && !model.run.isActive)
    }

    init() {}

    var body: some View {
        Group {
            if !model.isReady {
                FactumLoadingView()
                    .transition(.opacity)
            } else if !model.settings.onboardingDone {
                OnboardingView {
                    router.selection = .today
                    openPendingLink()
                }
            } else {
                MainTabs()
                    .transition(.opacity)
            }
        }
        .animation(Motion.smooth, value: model.isReady)
        .environment(router)
        .onChange(of: scenePhase, initial: true) { _, phase in
            Task {
                // Without this, new Health data would not reach Today while the app is open.
                await model.sceneChanged(active: phase == .active)
                if phase == .active { openPendingAction() }
            }
        }
        .onChange(of: model.pendingAction) { openPendingAction() }
        // Cold start: the link arrives before the model is loaded. Warm start: at once.
        .onOpenURL { url in
            guard let link = DeepLink(url) else { return }
            router.pendingLink = link
            openPendingLink()
        }
        .onChange(of: model.isReady) { openPendingLink() }
        // A product chosen on the App Store. It waits for onboarding and for a run to be over.
        .task(id: promotedGate) { await startPromotedPurchase() }
        .alert(
            purchaseMessage ?? "",
            isPresented: Binding(get: { purchaseMessage != nil }, set: { if !$0 { purchaseMessage = nil } })
        ) {}
        // An App Intent that ran while the app was already in front.
        .onReceive(NotificationCenter.default.publisher(for: .factumPendingAction)) { _ in openPendingAction() }
        // The Watch hands a recap over for sharing, or the person on to the subscription.
        .onContinueUserActivity("tech.mander.factum.recap") { activity in
            router.selection = .today
            if activity.userInfo?["type"] as? String == "pro" {
                router.paywallRequest = .watchApp
            } else {
                if let day = (activity.userInfo?["day"] as? String).flatMap(DayStamp.init(iso:)) {
                    model.askForRecap(of: day)
                }
                router.recapRequest = .day
            }
        }
    }

    /// A `factum://` link, once. Kept while the app is loading or onboarding is on screen.
    private func openPendingLink() {
        guard model.isReady, model.settings.onboardingDone, let link = router.pendingLink else { return }
        router.pendingLink = nil
        switch link {
        case .today:
            router.selection = .today
        case .go:
            router.selection = .go
        case .collection:
            router.selection = .collection
        case .recap(let type):
            router.selection = .today
            router.recapRequest = type
        case .pro:
            // Today asks `shouldShowPaywall`, so never before the first reveal or during a run.
            router.selection = .today
            router.paywallRequest = .fullHistory
        }
    }

    private func startPromotedPurchase() async {
        guard promotedGate.plan != nil, promotedGate.isClear else { return }
        // Let the screen that just appeared settle. A change of the gate cancels the wait.
        guard (try? await Task.sleep(for: .seconds(1))) != nil,
            let promoted = model.takePromotedPurchase()
        else { return }
        // Its own task: taking the purchase changes the gate, which cancels this one.
        Task {
            model.paywallAppeared()
            let outcome = await model.purchase(promoted.plan, using: purchaseAction, winBackOffer: promoted.offer)
            model.paywallDisappeared()
            switch outcome {
            case .success, .cancelled: break
            case .pending: purchaseMessage = L10n.string("paywall.pending")
            case .failed: purchaseMessage = L10n.string("paywall.failed")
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
    @Environment(\.requestReview) private var requestReview
    /// Tabs picked by hand. The app moving itself to another tab does not tick.
    @State private var tabTaps = 0

    // Written out: Xcode 27's @State macro stops the compiler synthesizing this one.
    init() {}

    private var selection: Binding<AppTab> {
        Binding(
            get: { router.selection },
            set: { tab in
                if tab != router.selection { tabTaps += 1 }
                router.selection = tab
            })
    }

    var body: some View {
        TabView(selection: selection) {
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
        .factumHaptic(.selection, trigger: tabTaps)
        // A card shared from any screen is one win a day.
        .onReceive(NotificationCenter.default.publisher(for: .factumCardShared)) { _ in
            model.recordWin("share:\(model.today.dayNumber)")
        }
        .task(id: model.reviewTick) { await askForReview() }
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

    /// A moment after a win, and only when nothing is in the way. The model decides the rest.
    private func askForReview() async {
        guard model.reviewTick > 0, (try? await Task.sleep(for: .seconds(2))) != nil,
            Self.isUncovered, model.takeReviewRequest()
        else { return }
        requestReview()
    }

    /// In front, with no sheet, cover, alert or share sheet over the tabs.
    private static var isUncovered: Bool {
        let scene = UIApplication.shared.connectedScenes
            .compactMap { $0 as? UIWindowScene }
            .first { $0.activationState == .foregroundActive }
        guard let root = scene?.keyWindow?.rootViewController else { return false }
        return root.presentedViewController == nil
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
