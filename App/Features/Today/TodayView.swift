import FactumCore
import FactumDesign
import FactumSystem
import SwiftUI

/// Today: the reveal the first time there is a new comparison, then resting on it. Pull down to
/// replay, swipe up for the story.
struct TodayView: View {
    @Environment(AppModel.self) private var model
    @Environment(AppRouter.self) private var router
    @Environment(\.scenePhase) private var scenePhase
    @Environment(\.accessibilityVoiceOverEnabled) private var voiceOver
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @FactumEffects private var effects

    @State private var clock = TodayRevealClock()
    @State private var storyShade = 0.0
    @State private var isVisible = false
    @State private var sheet: Sheet? = nil
    @State private var isConnecting = false
    /// Goes up each time a reveal lands.
    @State private var cheers = 0
    @State private var cover: Recap? = nil
    @State private var notice: Notice? = nil

    init() {}

    private static let widgetOfferedKey = "factum.widgetOffered"

    private enum Sheet: String, Identifiable {
        case settings, paywall, widget
        var id: String { rawValue }
    }

    /// Why a recap did not open, or the question to ask first.
    private struct Notice: Identifiable {
        var title: String
        var message: String
        /// Set for an impossible looking distance: the recap to confirm.
        var confirm: RecapType? = nil
        /// Explains notifications before the system asks. One button, as the guidelines ask.
        var asksNotifications = false
        var id: String { title + message }
    }

    // Split in three so the type checker never has to take it all at once.
    var body: some View {
        observed
            .sheet(item: $sheet, onDismiss: { startRevealIfNeeded() }) { sheet in
                Group {
                    switch sheet {
                    case .settings: SettingsView()
                    case .paywall: PaywallView()
                    case .widget: WidgetGuideView()
                    }
                }
                .tint(Color.factumLime)
            }
            .fullScreenCover(item: $cover) { recap in
                RecapPlayerView(recap: recap)
                    .tint(Color.factumLime)
            }
            .alert(
                notice?.title ?? "", isPresented: isShowingNotice, presenting: notice
            ) { notice in
                if notice.asksNotifications {
                    Button(L10n.string("onboarding.continue")) {
                        Task { await model.requestNotificationPermission() }
                    }
                } else if let type = notice.confirm {
                    Button(L10n.string("today.confirm.yes")) { confirm(type) }
                    Button(L10n.string("today.confirm.no"), role: .cancel) {}
                } else {
                    Button(L10n.string("today.notice.ok"), role: .cancel) {}
                }
            } message: { notice in
                Text(notice.message)
            }
    }

    private var isShowingNotice: Binding<Bool> {
        Binding(get: { notice != nil }, set: { if !$0 { notice = nil } })
    }

    private var observed: some View {
        screen
            .factumHaptic(.soft, trigger: clock.softHaptics)
            .factumHaptic(.firm, trigger: clock.firmHaptics)
            .onChange(of: clock.firmHaptics) {
                FactumSound.reveal.play()
                cheers += 1
            }
            .task { await model.loadToday() }
            .onAppear {
                isVisible = true
                startRevealIfNeeded()
                openRequested()
            }
            .onDisappear {
                isVisible = false
                clock.finish()
            }
            .onChange(of: pendingKey) { startRevealIfNeeded() }
            .onChange(of: scenePhase) { startRevealIfNeeded() }
            .onChange(of: voiceOver) { if voiceOver { clock.finish() } }
            .onChange(of: router.recapRequest) { openRequested() }
            .onChange(of: router.paywallRequest) { openRequested() }
    }

    private var screen: some View {
        NavigationStack {
            ZStack {
                backdrop
                GeometryReader { proxy in
                    ScrollView {
                        VStack(spacing: 0) {
                            page.frame(maxWidth: .infinity, minHeight: proxy.size.height, alignment: .bottomLeading)
                            if !clock.isPlaying, !needsReveal, let result = content?.comparison {
                                TodayStory(result: result) { open(.day) }
                                    // Past the tab bar, which the scrolled content runs under.
                                    .padding(.top, 96)
                            }
                        }
                    }
                    .scrollIndicators(.hidden)
                    .scrollDisabled(isRevealing)
                    .refreshable { await pullToReplay() }
                    .onScrollGeometryChange(for: Double.self) { geometry in
                        min(max((geometry.contentOffset.y + geometry.contentInsets.top) / 240, 0), 1)
                    } action: { _, shade in
                        storyShade = shade
                    }
                }
                if isRevealing {
                    if let content {
                        TodayRevealHeader(content: content, frame: revealFrame)
                    }
                    skipButton
                }
                if cheers > 0 {
                    CelebrationOverlay()
                        .id(cheers)
                }
            }
            .toolbar { toolbarItems }
            .toolbarVisibility(isRevealing ? .hidden : .automatic, for: .navigationBar, .tabBar)
        }
        .tint(Color.factumTextPrimary)
    }

    // MARK: What to show

    private var content: TodayRevealContent? {
        guard case .ready(let recap, _) = model.todayState else { return nil }
        return TodayRevealContent(recap: recap, model: model)
    }

    /// The reveal that is waiting to play, if any.
    private var pendingKey: String? {
        model.revealPending ? content?.key : nil
    }

    private var needsReveal: Bool {
        guard let pendingKey else { return false }
        return clock.key != pendingKey && !voiceOver
    }

    private var isRevealing: Bool { clock.isPlaying || needsReveal }

    /// Before the clock starts there must be no flash of the finished screen.
    private var revealFrame: TodayRevealFrame { needsReveal ? .start : clock.frame }

    @ViewBuilder
    private var backdrop: some View {
        ZStack {
            if let content {
                TodayRevealBackdrop(content: content, frame: revealFrame)
                    .factumDrift()
            } else {
                FactumGradientBackdrop()
            }
            Color.factumInk.opacity(0.85 * storyShade).ignoresSafeArea()
        }
        .allowsHitTesting(false)
    }

    private var page: some View {
        VStack(alignment: .leading, spacing: 14) {
            Spacer(minLength: 0)
            if model.isExample {
                exampleRow
            }
            switch model.todayState {
            case .loading:
                quiet(title: L10n.string("today.loading"))
                    .factumSkeleton(true)
            case .noData:
                quiet(title: L10n.string("today.empty", weekday))
                    .accessibilityIdentifier("today.empty")
            case .tooLittle:
                quiet(title: L10n.string("today.toolittle", weekday))
                    .accessibilityIdentifier("today.empty")
            case .paused(let snapshot):
                paused(metres: snapshot.headlineMetres)
            case .confirm(_, _, let metres):
                bigNumber(metres: metres)
            case .ready:
                if let content {
                    TodayRevealText(content: content, frame: revealFrame)
                        .accessibilityElement(children: voiceOver ? .combine : .contain)
                }
            }
        }
        .padding(.bottom, 24)
    }

    private var weekday: String {
        model.today.startDate(timeZone: .current).formatted(.dateTime.weekday(.wide))
    }

    private var exampleRow: some View {
        ViewThatFits(in: .horizontal) {
            HStack { exampleLabel; Spacer(); connectButton }
            VStack(alignment: .leading) { exampleLabel; connectButton }
        }
        .padding(.horizontal, Metrics.textMargin)
        // Out of the way of the reveal, but in the layout so nothing jumps.
        .opacity(isRevealing ? 0 : 1)
        .disabled(isRevealing)
    }

    private var exampleLabel: some View {
        Text(L10n.string("today.example.label"))
            .font(.subheadline.weight(.semibold))
            .foregroundStyle(Color.factumTextPrimary)
            .padding(.horizontal, 12)
            .padding(.vertical, 6)
            // It can sit on a bright part of the photo.
            .background(Color.factumInk.opacity(0.6), in: Capsule())
            .padding(.leading, -12)
            .accessibilityIdentifier("today.exampleLabel")
    }

    private var connectButton: some View {
        Button {
            guard !isConnecting else { return }
            isConnecting = true
            Task {
                _ = await model.connectHealth()
                isConnecting = false
            }
        } label: {
            Text(L10n.string("today.example.connect"))
                .opacity(isConnecting ? 0 : 1)
                .overlay { if isConnecting { ProgressView() } }
        }
        .factumPressHaptic(isConnecting)
        .buttonStyle(.glass)
        .controlSize(.large)
    }

    /// A calm screen with one sentence.
    private func quiet(title: String) -> some View {
        LimeHeadline(title, spec: .goalLine)
            .padding(.horizontal, Metrics.textMargin)
    }

    private func paused(metres: Double) -> some View {
        VStack(alignment: .leading, spacing: 16) {
            HeroNumberLine(metres: metres, units: model.settings.units)
            DetailText(L10n.string("today.paused"))
            Button(L10n.string("today.settings")) { sheet = .settings }
                .buttonStyle(.factumGlassSecondary)
        }
        .padding(.horizontal, Metrics.textMargin)
    }

    private func bigNumber(metres: Double) -> some View {
        VStack(alignment: .leading, spacing: 16) {
            LimeHeadline(
                L10n.string("today.confirm.title", FactumFormat.distance(metres, units: model.settings.units)),
                spec: .restHeadline)
            Button(L10n.string("today.confirm.yes")) { confirm(.day) }
                .buttonStyle(.factumGlassSecondary)
        }
        .padding(.horizontal, Metrics.textMargin)
    }

    /// Covers the screen during the reveal: a tap moves on.
    private var skipButton: some View {
        Button {
            clock.advance()
        } label: {
            Color.clear.contentShape(.rect)
        }
        .buttonStyle(.plain)
        .ignoresSafeArea()
        .accessibilityLabel(Text(L10n.string("today.reveal.skip")))
        .accessibilityIdentifier("today.reveal")
    }

    // MARK: Toolbar

    @ToolbarContentBuilder
    private var toolbarItems: some ToolbarContent {
        ToolbarItemGroup(placement: .topBarLeading) {
            Button(L10n.string("today.day.button")) { open(.day) }
                .accessibilityIdentifier("today.openDay")
            Button(L10n.string("today.week.button")) { open(.week) }
                .accessibilityIdentifier("today.openWeek")
        }
        // Month recaps are Pro. Free users see the button only once a paywall may be shown.
        if model.isPro || model.shouldShowPaywall(.proFeature(.monthAndYearFeats)) {
            ToolbarItem(placement: .topBarTrailing) {
                Button(L10n.string("today.month.button"), systemImage: "calendar") { open(.month) }
                    .accessibilityIdentifier("today.openMonth")
            }
        }
        ToolbarItem(placement: .topBarTrailing) {
            Button(L10n.string("today.settings"), systemImage: "gearshape") { sheet = .settings }
                .accessibilityIdentifier("settings.open")
        }
    }

    // MARK: Actions

    private func startRevealIfNeeded() {
        guard isVisible, scenePhase == .active, cover == nil, sheet == nil, let content, let key = pendingKey else { return }
        if voiceOver {
            // One sentence, read at once. Automatic advance stops.
            revealFinished()
        } else if clock.key != key {
            play(content)
        }
    }

    private func play(_ content: TodayRevealContent) {
        let verdict = content.comparison?.verdict.kind
        let plan = TodayRevealClock.Plan(
            key: content.key, hasComparison: content.comparison != nil,
            reached: verdict != nil && verdict != .almost,
            automatic: !dynamicTypeSize.isAccessibilitySize, animates: effects.animatesDrawings)
        clock.play(plan) { revealFinished() }
    }

    private func revealFinished() {
        Task {
            let first = model.revealPending
            await model.markRevealed()
            guard first, !model.isExample else { return }
            // Someone who started on the example day is asked after their own first reveal.
            if model.notificationPermission == .notDetermined {
                notice = Notice(
                    title: L10n.string("today.notifications.title"),
                    message: L10n.string("onboarding.notifications.body"), asksNotifications: true)
                return
            }
            // Once: the widget, after the cheering has died down.
            // Not under the UI tests, which would find a sheet they did not ask for.
            if !ProcessInfo.processInfo.arguments.contains(where: { $0.hasPrefix("-factum.") }),
                !UserDefaults.standard.bool(forKey: Self.widgetOfferedKey),
                !model.shouldShowPaywall(.afterReveal(revealCount: model.settings.revealCount)) {
                try? await Task.sleep(for: .seconds(3.5))
                // Not over an alert, the story or the guide someone already opened.
                guard isVisible, cover == nil, sheet == nil, notice == nil, storyShade == 0,
                    !UserDefaults.standard.bool(forKey: Self.widgetOfferedKey)
                else { return }
                UserDefaults.standard.set(true, forKey: Self.widgetOfferedKey)
                sheet = .widget
                return
            }
            // Once, after the third reveal.
            guard model.shouldShowPaywall(.afterReveal(revealCount: model.settings.revealCount)) else { return }
            try? await Task.sleep(for: .seconds(1.5))
            if isVisible, cover == nil, sheet == nil { sheet = .paywall }
        }
    }

    private func pullToReplay() async {
        await model.loadToday()
        if !voiceOver, let content {
            play(content)
        }
    }

    private func openRequested() {
        if let feature = router.paywallRequest {
            router.paywallRequest = nil
            Task {
                // At a cold start the plan is not read yet.
                await model.start()
                if model.shouldShowPaywall(.proFeature(feature)) { sheet = .paywall }
            }
        }
        guard let type = router.recapRequest else { return }
        router.recapRequest = nil
        sheet = nil
        open(type)
    }

    private func open(_ type: RecapType) {
        clock.finish()
        Task { handle(await model.recap(type, containing: model.today), type: type) }
    }

    private func confirm(_ type: RecapType) {
        Task {
            let outcome = await model.confirmBigNumber(type, containing: model.today)
            // For today the confirmed comparison shows here, with its reveal.
            if type != .day || outcome.recap == nil { handle(outcome, type: type) }
        }
    }

    private func handle(_ outcome: RecapOutcome, type: RecapType) {
        switch outcome {
        case .recap(let recap, _):
            Task { await model.markRecapOpened(recap) }
            cover = recap
        case .needsConfirmation(_, let metres):
            let distance = FactumFormat.distance(metres, units: model.settings.units)
            notice = Notice(title: L10n.string("today.confirm.title", distance), message: "", confirm: type)
        case .unavailable(let reason):
            notice = unavailable(reason, type: type)
        case .paused:
            notice = Notice(title: title(type), message: L10n.string("today.paused"))
        case .locked(let feature):
            if model.shouldShowPaywall(.proFeature(feature)) { sheet = .paywall }
        }
    }

    private func title(_ type: RecapType) -> String {
        switch type {
        case .day: L10n.string("today.day.button")
        case .week: L10n.string("today.week.button")
        case .month: L10n.string("today.month.button")
        }
    }

    private func unavailable(_ reason: RecapAvailability, type: RecapType) -> Notice {
        let empty: String
        let little: String
        let early: String
        switch type {
        case .day:
            empty = L10n.string("today.empty", weekday)
            little = L10n.string("today.toolittle", weekday)
            early = empty
        case .week:
            empty = L10n.string("today.week.empty")
            little = L10n.string("today.week.toolittle")
            early = L10n.string("today.week.notenough")
        case .month:
            empty = L10n.string("today.month.empty")
            little = L10n.string("today.month.toolittle")
            early = L10n.string("today.month.notenough")
        }
        let message =
            switch reason {
            case .tooLittle: little
            case .notEnoughDays: early
            case .noData, .ready, .needsConfirmation: empty
            }
        return Notice(title: title(type), message: message)
    }
}

/// The plain number, for when there is no comparison to make.
private struct HeroNumberLine: View {
    let metres: Double
    let units: UnitsPreference

    var body: some View {
        let parts = RecapStory.split(number: FactumFormat.distance(metres, units: units))
        HeroNumber(parts.value, unit: parts.unit, spec: .heroDaily)
            .accessibilityIdentifier("today.distance")
    }
}
