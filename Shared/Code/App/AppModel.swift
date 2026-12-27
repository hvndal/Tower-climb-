import FactumContent
import FactumCore
import FactumRun
import FactumSystem
import Foundation
import Observation
import StoreKit
import SwiftUI
#if canImport(WidgetKit)
import WidgetKit
#endif

/// Older name, still used by the first screens.
typealias AppEnvironment = AppModel

/// What the Today screen shows.
enum TodayState: Equatable {
    case loading
    /// No data for today. Calm, never a failure.
    case noData
    /// Under 100 m.
    case tooLittle(ActivitySnapshot)
    /// "Pause recaps" is on: numbers only.
    case paused(ActivitySnapshot)
    /// Over 150 km: show the number and ask "Is that right?" (`confirmBigNumber`).
    case confirm(Recap, ActivitySnapshot, metres: Double)
    case ready(Recap, ActivitySnapshot)

    var snapshot: ActivitySnapshot? {
        switch self {
        case .loading, .noData: nil
        case .tooLittle(let snapshot), .paused(let snapshot), .confirm(_, let snapshot, _), .ready(_, let snapshot): snapshot
        }
    }

    var recap: Recap? {
        switch self {
        case .confirm(let recap, _, _), .ready(let recap, _): recap
        case .loading, .noData, .tooLittle, .paused: nil
        }
    }

    /// Today's comparison, the one Today rests on.
    var comparison: ComparisonResult? { recap?.card(.forComparison)?.payload.comparisonResult }
}

/// Something in the Collection, looked up in the catalogue.
enum CatalogItem {
    case comparison(Comparison)
    case feat(Feat)

    var photoID: String? {
        switch self {
        case .comparison(let row): row.photoID
        case .feat(let feat): feat.photoID
        }
    }
}

/// The one model every screen uses. Put it in the environment and read it with
/// `@Environment(AppModel.self)`. Properties are for reading; change things with the methods.
///
/// Every `async` method starts the model first if needed, so screens can call them at any time.
@MainActor @Observable
final class AppModel {
    let options: LaunchOptions
    let catalog: any ContentCatalog
    let photos: PhotoManifest?
    let shared: SharedStore
    /// The live run. Start it with `startRun`, then use its `pause`, `resume`, `end` and `discard`.
    let run: RunController

    /// Settings, entitlement and today are loaded. Until then `settings` holds defaults.
    var isReady = false
    /// The labelled example day is on screen ("Not now" in onboarding, or `-factum.demo`).
    var isExample: Bool
    var today: DayStamp
    var calendar: CalendarContext
    var settings = UserSettings()
    var entitlement = Entitlement.free
    var usesWheelchair = false
    var todayState = TodayState.loading
    /// Today has a comparison the person has not seen revealed yet.
    var revealPending = false
    /// The system Health sheet has not been shown. Read access can never be checked beyond that.
    var healthAccessRequestNeeded = false
    var notificationPermission = NotificationPermission.notDetermined
    /// Newest first, limited to what the plan shows.
    var collection: [CollectionEntry] = []
    /// Older entries hidden on the free plan. Nothing is ever deleted.
    var lockedCollectionCount = 0
    /// Newest first, limited like `collection`.
    var runs: [RunRecord] = []
    /// Empty until `loadOffers` has run.
    var offers: [ProOffer] = []
    /// A tap on a notification asked for this. Read it with `consumePendingAction`.
    var pendingAction: SharedStore.PendingAction?
    /// Goes up when this may be a good moment to ask for a rating. See `takeReviewRequest`.
    var reviewTick = 0
    /// A product the person chose on the App Store. Read it with `takePromotedPurchase`.
    var promotedPlan: ProPlan?

    private(set) var health: any HealthDataSource
    var location: any LocationSource { services.location }
    var store: any FactumStore { services.store }
    var entitlements: any EntitlementSource { services.entitlements }

    @ObservationIgnored private var services: AppServices
    @ObservationIgnored private var recaps: RecapService
    @ObservationIgnored private let gate = FeatureGate()
    @ObservationIgnored private let planner = RecapNotificationPlanner()
    @ObservationIgnored private let assembler = RecapAssembler()
    @ObservationIgnored private var startTask: Task<Void, Never>?
    @ObservationIgnored private var entitlementTask: Task<Void, Never>?
    @ObservationIgnored private var sceneActive = false
    @ObservationIgnored private var lastActivityUpdate = Date.distantPast
    @ObservationIgnored private var lastActivityDisplay: RunDisplay?
    @ObservationIgnored private let launchedAt: Date
    @ObservationIgnored private var lastWinAt: Date?
    @ObservationIgnored private var lastPaywallAt: Date?
    @ObservationIgnored private var paywallsOnScreen = 0
    /// The day of the notification behind the last pending action. Read with `takeRecapDay`.
    @ObservationIgnored private var recapDay: DayStamp?
    #if os(iOS)
    @ObservationIgnored private var promotedOffer: Product.SubscriptionOffer?
    @ObservationIgnored private var purchaseIntentTask: Task<Void, Never>?
    #endif
    #if os(iOS) || os(watchOS)
    @ObservationIgnored private let products = StoreKitProducts()
    @ObservationIgnored private let speech = SpokenCountdown()
    @ObservationIgnored private var watchSync: WatchSync?
    #endif

    init(options: LaunchOptions = .current, services injected: AppServices? = nil) {
        let relay = TapRelay()
        let services = injected ?? AppServices.make(options: options) { recap, date in relay.send(recap, date) }
        let calendar = CalendarContext(calendar: .current)
        self.services = services
        self.options = options
        self.calendar = calendar
        self.catalog = services.catalog
        self.photos = services.photos
        self.shared = services.shared
        self.launchedAt = services.now()
        self.isExample = options.isDemo
        self.health = services.health
        self.today = options.today ?? (options.isDemo ? ExampleData.today : calendar.day(of: services.now()))
        self.recaps = RecapService(store: services.store, catalog: services.catalog)
        self.run = RunController(
            location: services.location, steps: services.steps, recorder: services.recorder, now: services.now)

        relay.handler = { [weak self] recap, date in self?.notificationTapped(recap, deliveredAt: date) }
        connectRun()
        #if os(iOS) || os(watchOS)
        if !options.isDemo, injected == nil { connectWatch() }
        #endif
        #if os(iOS)
        // From launch, so a purchase that started on the App Store is not missed.
        if !options.isDemo, injected == nil { listenForPurchaseIntents() }
        #endif
        // At launch, also in the background, so Health deliveries have somewhere to go.
        Task { [weak self] in await self?.start() }
    }

    // MARK: Lifecycle

    /// Loads everything once. Screens need not call it.
    func start() async {
        if let startTask { return await startTask.value }
        let task = Task { await self.load() }
        startTask = task
        await task.value
    }

    private func load() async {
        if options.reset {
            try? await services.store.deleteAll()
            services.localState.save(LocalState())
            shared.setTodaySummary(nil)
            await services.notifications.cancel([NoticeID.recap, NoticeID.trial])
        }
        var loaded = (try? await services.store.settings()) ?? UserSettings()
        let stored = loaded
        // The surprise deck's seed, made once per install. Demo mode is always the same.
        if loaded.installSeed == 0 { loaded.installSeed = options.isDemo ? 1 : UInt64.random(in: 1 ... .max) }
        if let seed = options.seed { loaded.installSeed = seed }
        if options.skipOnboarding { loaded.onboardingDone = true }
        if loaded != stored { try? await services.store.save(loaded) }
        settings = loaded

        await applyWheelchair()
        observeTimeZone()
        entitlement = await services.entitlements.current()
        listenForEntitlements()
        notificationPermission = await services.notifications.permission()
        healthAccessRequestNeeded = await health.authorizationRequestNeeded()

        if options.isDemo {
            await seedExample(into: services.store, history: !options.reset)
        } else if settings.onboardingDone, healthAccessRequestNeeded {
            // "Not now" last time: the example day again, until Health is connected.
            await enterExample()
        }
        if !options.isDemo, let background = services.health as? any BackgroundHealthSource {
            await background.setUpdateHandler { [weak self] in await self?.healthDataChanged() }
        }
        await run.recover(saved: services.localState.load().activeRun)
        #if os(iOS)
        // A run that was too short to keep, or ended by the crash, can still be on the Lock Screen.
        if !run.isActive { await RunLiveActivityController.endAll() }
        #endif
        await reloadCollectionNow()
        isReady = true
    }

    /// Call from the root view whenever the scene phase changes.
    func sceneChanged(active: Bool) async {
        sceneActive = active
        if active { await refresh() }
    }

    /// The app came to the front: a new day, new data, maybe a new subscription.
    func refresh() async {
        await start()
        sceneActive = true
        refreshDay()
        entitlement = await services.entitlements.current()
        notificationPermission = await services.notifications.permission()
        healthAccessRequestNeeded = await health.authorizationRequestNeeded()
        // A locked phone can have stopped the listening for new data.
        if !options.isDemo, let background = services.health as? any BackgroundHealthSource {
            await background.restartUpdates()
        }
        await applyWheelchair()
        await scheduleTrialReminder()
        await loadToday()
        await reloadCollectionNow()
    }

    private func refreshDay() {
        calendar = CalendarContext(calendar: .current)
        today = options.today ?? (isExample ? ExampleData.today : calendar.day(of: services.now()))
        observeTimeZone()
    }

    private func observeTimeZone() {
        guard !isExample else { return }
        var local = services.localState.load()
        local.observe(timeZone: calendar.timeZoneIdentifier, on: today)
        services.localState.save(local)
    }

    private func healthDataChanged() async {
        await start()
        if sceneActive { await loadToday() } else { await updateInBackground() }
    }

    /// New samples while the person is not looking: widgets and tonight's notification, and no card
    /// is drawn from the deck.
    func updateInBackground() async {
        await start()
        guard !isExample else { return }
        refreshDay()
        guard let snapshot = await snapshot(for: .day(today)) else { return }
        let id = Recap.id(type: .day, first: today)
        let stored = try? await services.store.recap(id: id)
        let main = stored.flatMap { recaps.refreshedMainResult(of: $0, metres: snapshot.headlineMetres) }
        publishSummary(snapshot, main: settings.recapsPaused ? nil : main)
        await scheduleNotification(for: snapshot)
    }

    // MARK: Health

    /// Everything Health has for a period, with the wheelchair choice applied. Nil when it cannot be
    /// read (for example while the phone is locked).
    func snapshot(for period: ActivityPeriod) async -> ActivitySnapshot? {
        guard var snapshot = try? await health.snapshot(for: period, calendar: calendar) else { return nil }
        if !(health is any WheelchairAwareHealthSource), let override = settings.wheelchairOverride {
            snapshot = HealthSnapshotBuilder.applying(wheelchair: override, to: snapshot)
        }
        if !isExample { snapshot.timeZoneChanged = services.localState.load().timeZoneChanged(in: period) }
        return snapshot
    }

    /// Shows the system Health sheet and, from the example day, switches to the person's own data.
    /// Returns false only when the request itself failed.
    @discardableResult
    func connectHealth() async -> Bool {
        await start()
        let real = services.health
        do { try await real.requestAuthorization() } catch { return false }
        if isExample, !options.isDemo {
            isExample = false
            health = real
            recaps = RecapService(store: services.store, catalog: catalog)
            refreshDay()
        }
        healthAccessRequestNeeded = false
        await applyWheelchair()
        await loadToday()
        return true
    }

    /// "Not now": the app opens on a clearly labelled example day. Nothing of it is saved.
    func showExampleDay() async {
        await start()
        await enterExample()
        await updateSettings { $0.onboardingDone = true }
        await loadToday()
    }

    private func enterExample() async {
        guard !options.isDemo else { return }
        isExample = true
        health = DemoHealthDataSource()
        today = ExampleData.today
        let store = InMemoryFactumStore(settings: settings)
        await seedExample(into: store, history: false)
        recaps = RecapService(store: store, catalog: catalog)
    }

    private func seedExample(into store: any FactumStore, history: Bool) async {
        let day = today
        if (try? await store.recap(id: Recap.id(type: .day, first: day))) == nil,
            let recap = DemoData.dayRecap(on: day, catalog: catalog) {
            try? await store.save(recap)
        }
        if history { await DemoData.seedHistory(into: store, today: day, catalog: catalog) }
    }

    private func applyWheelchair() async {
        if let aware = health as? any WheelchairAwareHealthSource {
            await aware.setWheelchairOverride(settings.wheelchairOverride)
            usesWheelchair = await aware.usesWheelchair()
        } else {
            usesWheelchair = settings.wheelchairOverride ?? false
        }
    }

    // MARK: Today and the reveal

    /// Reads today and opens today's recap. This is the person looking, so it may draw from the deck.
    func loadToday() async {
        await start()
        let day = today
        guard let snapshot = await snapshot(for: .day(day)) else {
            todayState = .noData
            return
        }
        let state: TodayState
        if settings.recapsPaused {
            state = snapshot.hasData ? .paused(snapshot) : .noData
        } else {
            switch await open(.day, period: .day(day), snapshot: snapshot) {
            case .recap(let recap, _): state = .ready(recap, snapshot)
            case .needsConfirmation(let recap, let metres): state = .confirm(recap, snapshot, metres: metres)
            case .unavailable(.tooLittle): state = .tooLittle(snapshot)
            case .unavailable, .paused, .locked: state = .noData
            }
        }
        // The day may have changed while reading.
        guard day == today else { return }
        todayState = state
        revealPending = revealKey.map { $0 != services.localState.load().revealedKey } ?? false
        publishSummary(snapshot, main: state.comparison)
        await scheduleNotification(for: snapshot)
        sendToWatch()
    }

    private var revealKey: String? {
        guard let recap = todayState.recap, let comparison = todayState.comparison else { return nil }
        return "\(recap.id)|\(comparison.comparisonID)"
    }

    /// The reveal finished (or was skipped). Today opens at rest from now on.
    func markRevealed() async {
        await start()
        guard revealPending, let key = revealKey, let recap = todayState.recap else { return }
        revealPending = false
        var local = services.localState.load()
        local.revealedKey = key
        services.localState.save(local)
        await updateSettings { $0.revealCount += 1 }
        await markSeen(.forComparison, in: recap)
    }

    /// The day for the very first reveal: today if it has something to show, else the best of the
    /// last seven days. Nil when there is nothing at all.
    func firstRevealDay() async -> DayStamp? {
        await start()
        let todayMetres = await snapshot(for: .day(today))?.headlineMetres ?? 0
        // A few metres this morning should not stand in front of a good day this week.
        if todayMetres >= RecapAssembler.smallDayMetres { return today }
        let best = try? await health.bestRecentDay(endingOn: today.adding(days: -1), days: 7, calendar: calendar)
        if let best, best.headlineMetres >= RecapAssembler.smallDayMetres { return best.period.first }
        if todayMetres >= RecapAssembler.minimumMetres { return today }
        guard let best, best.headlineMetres >= RecapAssembler.minimumMetres else { return nil }
        return best.period.first
    }

    // MARK: Recaps

    static func period(_ type: RecapType, containing day: DayStamp, calendar: CalendarContext) -> ActivityPeriod {
        RecapService.period(type, containing: day, calendar: calendar)
    }

    /// Opens "Your day", "Your week" or "Your month". While the period is still running the recap is
    /// provisional ("so far"); afterwards it is stored once and never changes.
    func recap(_ type: RecapType, containing day: DayStamp) async -> RecapOutcome {
        await start()
        return await open(type, period: Self.period(type, containing: day, calendar: calendar), snapshot: nil)
    }

    private func open(_ type: RecapType, period: ActivityPeriod, snapshot: ActivitySnapshot?) async -> RecapOutcome {
        if settings.recapsPaused { return .paused }
        if type == .month, !isAllowed(.monthAndYearFeats) { return .locked(.monthAndYearFeats) }
        if !isVisible(period.last) { return .locked(.olderRecaps) }
        var read = snapshot
        if read == nil { read = await self.snapshot(for: period) }
        guard let read else { return .unavailable(.noData) }
        return await recaps.open(request(type, snapshot: read))
    }

    private func request(_ type: RecapType, snapshot: ActivitySnapshot) -> RecapService.Request {
        let id = Recap.id(type: type, first: snapshot.period.first)
        return RecapService.Request(
            type: type, snapshot: snapshot, today: today, calendar: calendar, installSeed: settings.installSeed,
            region: Locale.current.region?.identifier,
            confirmedBigNumber: services.localState.load().confirmedRecapIDs.contains(id), now: services.now())
    }

    /// "Yes, that is right" for an impossible looking distance.
    func confirmBigNumber(_ type: RecapType, containing day: DayStamp) async -> RecapOutcome {
        await start()
        var local = services.localState.load()
        local.confirmedRecapIDs.insert(Recap.id(type: type, first: Self.period(type, containing: day, calendar: calendar).first))
        services.localState.save(local)
        let outcome = await recap(type, containing: day)
        if type == .day, day == today { await loadToday() }
        return outcome
    }

    /// The "Updated" version of a saved recap whose `hasUpdate` was true. It is not saved over it.
    func updatedRecap(_ stored: Recap) async -> Recap? {
        await start()
        guard let snapshot = await snapshot(for: stored.period) else { return nil }
        return await recaps.updated(stored, request: request(stored.type, snapshot: snapshot))
    }

    /// Stored recaps, newest first, as far back as the plan shows.
    func pastRecaps() async -> [Recap] {
        await start()
        guard !isExample || options.isDemo else { return [] }
        return ((try? await services.store.recaps()) ?? []).filter { isVisible($0.period.last) }
    }

    /// The person has seen this card, so its landmark joins the Collection.
    func markSeen(_ kind: RecapCardKind, in recap: Recap) async {
        if let entry = CollectionLogic.entry(for: kind, in: recap) { await addToCollection(entry) }
    }

    /// The same for a ride or swim comparison, which is not a card.
    func markSeen(_ result: ComparisonResult, in recap: Recap) async {
        await addToCollection(CollectionLogic.entry(for: result, period: recap.period))
    }

    /// The story was opened: no notification about it tonight.
    func markRecapOpened(_ recap: Recap) async {
        await start()
        guard recap.period.contains(today) else { return }
        var local = services.localState.load()
        local.openedRecapDay = today
        services.localState.save(local)
        await services.notifications.cancel([NoticeID.recap])
    }

    /// The finished sentence for a result, in the app's language. "me" is for share images.
    func sentence(for result: ComparisonResult, voice: LineVoice = .you) -> String? {
        guard let row = catalog.comparison(id: result.comparisonID) else { return nil }
        return ComparisonText.sentence(for: result, comparison: row, voice: voice)
    }

    func item(_ id: String) -> CatalogItem? {
        if let row = catalog.comparison(id: id) { return .comparison(row) }
        return catalog.feat(id: id).map(CatalogItem.feat)
    }

    /// Month and year feats (Pro). Nil when locked or nothing has been reached.
    func featMatch(_ window: PeriodKind) async -> (feat: Feat, verdict: Verdict)? {
        await start()
        guard window == .month || window == .year, isAllowed(.monthAndYearFeats) else { return nil }
        let period = window == .month ? ActivityPeriod.month(containing: today) : ActivityPeriod.year(containing: today)
        guard let snapshot = await snapshot(for: period) else { return nil }
        let matcher = FeatMatcher()
        let entries = (try? await services.store.collection()) ?? []
        guard let feat = matcher.match(
            snapshot, feats: catalog.feats, collection: entries, today: today, region: Locale.current.region?.identifier)
        else { return nil }
        return (feat, matcher.verdict(for: feat, in: snapshot))
    }

    /// The person has seen a month or year feat.
    func markSeen(_ feat: Feat, window: PeriodKind) async {
        let start = window == .month ? ActivityPeriod.month(containing: today).first : ActivityPeriod.year(containing: today).first
        await addToCollection(
            CollectionEntry(
                id: CollectionLogic.entryID(itemID: feat.id, periodStart: start, window: window),
                itemID: feat.id, day: start, window: window, metres: feat.metres ?? 0))
    }

    // MARK: Collection

    func reloadCollection() async {
        await start()
        await reloadCollectionNow()
    }

    private func reloadCollectionNow() async {
        let entries = (try? await services.store.collection()) ?? []
        collection = entries.filter { isVisible(min(CollectionLogic.lastDay(of: $0), today)) }
        lockedCollectionCount = entries.count - collection.count
        let allRuns = (try? await services.store.runs()) ?? []
        runs = allRuns.filter { isVisible(calendar.day(of: $0.startedAt)) }
    }

    private func addToCollection(_ entry: CollectionEntry) async {
        await start()
        // Nothing of the example day is the person's.
        guard !isExample || options.isDemo else { return }
        let existing = (try? await services.store.collection()) ?? []
        guard !existing.contains(where: { $0.id == entry.id }) else { return }
        try? await services.store.add(entry)
        await reloadCollectionNow()
    }

    // MARK: Settings

    /// The only way to change settings. Everything that depends on them follows.
    func updateSettings(_ change: (inout UserSettings) -> Void) async {
        await start()
        var new = settings
        change(&new)
        let old = settings
        guard new != old else { return }
        if new.onboardingDone, !old.onboardingDone { dropPendingRun() }
        settings = new
        try? await services.store.save(new)
        if new.wheelchairOverride != old.wheelchairOverride { await applyWheelchair() }
        if new.notificationsEnabled != old.notificationsEnabled || new.notificationTime != old.notificationTime
            || new.recapsPaused != old.recapsPaused {
            await services.notifications.cancel([NoticeID.recap])
            var local = services.localState.load()
            local.notificationDay = nil
            services.localState.save(local)
        }
        // Not for a reveal count: loading today is what led here.
        if new.wheelchairOverride != old.wheelchairOverride || new.recapsPaused != old.recapsPaused
            || new.units != old.units || new.notificationsEnabled != old.notificationsEnabled
            || new.notificationTime != old.notificationTime || new.hideNumbersOnLockScreen != old.hideNumbersOnLockScreen {
            await loadToday()
        }
        sendToWatch()
    }

    /// Onboarding is over (after the first reveal).
    func completeOnboarding() async {
        await updateSettings { $0.onboardingDone = true }
    }

    /// Ask only after the first reveal.
    @discardableResult
    func requestNotificationPermission() async -> Bool {
        await start()
        let granted = await services.notifications.requestPermission()
        notificationPermission = await services.notifications.permission()
        await updateSettings { $0.notificationsEnabled = granted }
        await scheduleTrialReminder()
        return granted
    }

    /// Feat kinds that can be switched off with `settings.excludedKinds`.
    var featKinds: [String] { Set(catalog.feats.map(\.kind)).filter { !$0.isEmpty }.sorted() }

    /// Deletes everything the app keeps and goes back to the first launch. Workouts already saved in
    /// Health belong to Health and are deleted there.
    func deleteAllData() async {
        await start()
        if run.isActive { await run.discard() } else { run.dismissSummary() }
        #if os(iOS)
        // A discarded run sends no event, so its Live Activity is ended here.
        await RunLiveActivityController.endAll()
        #endif
        try? await services.store.deleteAll()
        // The time of the delete goes to the Watch, which then deletes its own.
        services.localState.save(services.localState.load().reset(at: services.now()))
        shared.setTodaySummary(nil)
        reloadWidgets()
        await services.notifications.cancel([NoticeID.recap, NoticeID.trial])
        var fresh = UserSettings()
        fresh.installSeed = UInt64.random(in: 1 ... .max)
        try? await services.store.save(fresh)
        settings = fresh
        await applyWheelchair()
        if isExample, !options.isDemo {
            isExample = false
            health = services.health
            recaps = RecapService(store: services.store, catalog: catalog)
            refreshDay()
        }
        todayState = .loading
        revealPending = false
        await reloadCollectionNow()
        sendToWatch()
    }

    // MARK: Notifications and widgets

    private func scheduleNotification(for snapshot: ActivitySnapshot) async {
        guard !isExample, snapshot.period.first == today else { return }
        var local = services.localState.load()
        let parts = Calendar.current.dateComponents([.hour, .minute], from: services.now())
        let context = NotificationContext(
            today: today, todayMetres: snapshot.headlineMetres, calendar: calendar, settings: settings,
            alreadyScheduledToday: local.notificationDay == today, openedRecapToday: local.openedRecapDay == today,
            now: TimeOfDay(hour: parts.hour ?? 0, minute: parts.minute ?? 0))
        guard let notice = planner.notice(context, body: { L10n.string($0) }) else { return }
        await services.notifications.schedule(notice)
        local.notificationDay = today
        services.localState.save(local)
    }

    private func scheduleTrialReminder() async {
        let notice = RecapNotificationPlanner.trialNotice(
            entitlement, now: services.now(), timeZone: calendar.timeZone, body: L10n.string("notify.trial.body"))
        if let notice, await services.notifications.permission() == .authorized {
            await services.notifications.schedule(notice)
        } else {
            await services.notifications.cancel([NoticeID.trial])
        }
    }

    private func publishSummary(_ snapshot: ActivitySnapshot, main: ComparisonResult?) {
        let summary = TodaySummary(
            day: today, metres: snapshot.headlineMetres, steps: snapshot.steps, flights: snapshot.flightsClimbed,
            itemID: main?.comparisonID, verdict: main?.verdict ?? .none,
            photoID: main.flatMap { catalog.comparison(id: $0.comparisonID)?.photoID }, isExample: isExample,
            isPro: isPro, updatedAt: services.now(), units: settings.units,
            hidesNumbersOnLockScreen: settings.hideNumbersOnLockScreen)
        var unchanged = shared.todaySummary
        unchanged?.updatedAt = summary.updatedAt
        guard unchanged != summary else { return }
        shared.setTodaySummary(summary)
        reloadWidgets()
    }

    private func reloadWidgets() {
        #if canImport(WidgetKit)
        WidgetCenter.shared.reloadAllTimelines()
        #endif
    }

    private func notificationTapped(_ recap: RecapType, deliveredAt date: Date) {
        let action: SharedStore.PendingAction = recap == .week ? .showWeek : .showDay
        var local = services.localState.load()
        local.tappedNoticeDay = calendar.day(of: date)
        services.localState.save(local)
        shared.setPendingAction(action)
        pendingAction = action
    }

    /// What an intent, widget or notification asked to open, once.
    func consumePendingAction() -> SharedStore.PendingAction? {
        let action = shared.takePendingAction() ?? pendingAction
        pendingAction = nil
        if action != nil {
            var local = services.localState.load()
            recapDay = local.tappedNoticeDay
            local.tappedNoticeDay = nil
            services.localState.save(local)
        }
        return action
    }

    /// The next recap asked for is about `day`, as on a Watch handed over to the iPhone.
    func askForRecap(of day: DayStamp) {
        recapDay = day
    }

    /// The day the recap being asked for is about, once: the day of a tapped notification, which
    /// may be opened later, else today.
    func takeRecapDay() -> DayStamp {
        defer { recapDay = nil }
        return recapDay ?? today
    }

    /// A run asked for before onboarding was over does not start on its own afterwards.
    private func dropPendingRun() {
        if pendingAction == .startRun { pendingAction = nil }
        if let action = shared.takePendingAction(), action != .startRun { shared.setPendingAction(action) }
    }

    // MARK: Pro

    var isPro: Bool { entitlement.isPro(at: services.now()) }

    func isAllowed(_ feature: ProFeature) -> Bool {
        gate.isAllowed(feature, entitlement: entitlement, now: services.now())
    }

    func isAllowed(window: PeriodKind) -> Bool {
        gate.isAllowed(window: window, entitlement: entitlement, now: services.now())
    }

    /// Whether the free plan shows something from `day`.
    func isVisible(_ day: DayStamp) -> Bool {
        gate.isVisible(day, today: today, entitlement: entitlement, now: services.now())
    }

    /// Never before the first reveal and never during a run.
    func shouldShowPaywall(_ trigger: PaywallTrigger) -> Bool {
        gate.shouldShowPaywall(
            trigger, entitlement: entitlement, revealCount: settings.revealCount, isRunning: run.isActive,
            now: services.now())
    }

    private func listenForEntitlements() {
        let source = services.entitlements
        entitlementTask = Task { [weak self] in
            for await value in await source.changes() {
                guard let self else { return }
                await self.apply(value)
            }
        }
    }

    private func apply(_ value: Entitlement) async {
        guard value != entitlement else { return }
        entitlement = value
        await scheduleTrialReminder()
        await reloadCollectionNow()
        // The widgets read the plan from today's summary, so a purchase must publish it again.
        if isReady {
            if sceneActive { await loadToday() } else { await updateInBackground() }
        }
    }

    /// Fills `offers`. Leaves it empty when the store cannot be reached.
    func loadOffers() async {
        #if os(iOS) || os(watchOS)
        if !options.isDemo {
            offers = await products.offers()
            return
        }
        #endif
        offers = PaywallPricing.demoOffers
    }

    private func demoPurchase(_ plan: ProPlan) async -> PurchaseOutcome {
        let days = plan == .monthly ? 30 : plan == .sixMonths ? 182 : 365
        let bought = Entitlement(
            plan: plan, expiresAt: services.now().addingTimeInterval(Double(days) * 86_400), isTrial: plan == .yearly)
        if let demo = services.entitlements as? DemoEntitlementSource { await demo.set(bought) }
        await apply(bought)
        return .success
    }

    #if os(iOS)
    /// `action` is the view's `@Environment(\.purchase)`.
    func purchase(
        _ plan: ProPlan, using action: PurchaseAction, winBackOffer: Product.SubscriptionOffer? = nil
    ) async -> PurchaseOutcome {
        await start()
        if options.isDemo { return await demoPurchase(plan) }
        guard let product = await products.product(plan) else { return .failed }
        do {
            let options: Set<Product.PurchaseOption> = winBackOffer.map { [.winBackOffer($0)] } ?? []
            let outcome = await products.complete(try await action(product, options: options))
            await apply(await services.entitlements.current())
            return outcome
        } catch {
            return .failed
        }
    }
    #else
    func purchase(_ plan: ProPlan) async -> PurchaseOutcome {
        await start()
        if options.isDemo { return await demoPurchase(plan) }
        #if os(watchOS)
        guard let product = await products.product(plan) else { return .failed }
        do {
            let outcome = await products.complete(try await product.purchase())
            await apply(await services.entitlements.current())
            return outcome
        } catch {
            return .failed
        }
        #else
        return await demoPurchase(plan)
        #endif
    }
    #endif

    /// "Restore Purchases". False when the store could not be reached.
    func restorePurchases() async -> Bool {
        await start()
        var reached = true
        #if os(iOS) || os(watchOS)
        if !options.isDemo { reached = await products.restore() }
        #endif
        await apply(await services.entitlements.current())
        return reached
    }

    // MARK: Promoted purchases

    #if os(iOS)
    private func listenForPurchaseIntents() {
        purchaseIntentTask = Task { [weak self] in
            for await intent in PurchaseIntent.intents {
                guard let self else { return }
                guard let plan = ProPlan(productID: intent.product.id) else { continue }
                self.promotedOffer = intent.offer
                self.promotedPlan = plan
            }
        }
    }

    /// The promoted product and its offer, once. The caller buys it with `purchase`.
    func takePromotedPurchase() -> (plan: ProPlan, offer: Product.SubscriptionOffer?)? {
        guard let plan = promotedPlan else { return nil }
        let offer = promotedOffer
        promotedPlan = nil
        promotedOffer = nil
        return (plan, offer)
    }
    #endif

    // MARK: Ratings

    /// The person finished something worth finishing. `id` keeps one thing from counting twice.
    func recordWin(_ id: String) {
        guard settings.onboardingDone, !isExample, !ReviewPolicy.isSuppressed(arguments: ProcessInfo.processInfo.arguments)
        else { return }
        var local = services.localState.load()
        var history = local.review ?? ReviewHistory()
        guard history.recordWin(id) else { return }
        local.review = history
        services.localState.save(local)
        lastWinAt = services.now()
        reviewTick += 1
    }

    /// A screen that was in the way of a recent win has closed.
    func reviewMomentPassed() {
        if lastWinAt != nil { reviewTick += 1 }
    }

    /// The paywall or a purchase sheet came up. No rating is asked for on it or just after it.
    func paywallAppeared() {
        paywallsOnScreen += 1
        lastWinAt = nil
    }

    func paywallDisappeared() {
        paywallsOnScreen = max(0, paywallsOnScreen - 1)
        lastPaywallAt = services.now()
        lastWinAt = nil
    }

    /// True when StoreKit's review request should be made now. It is then counted as made.
    func takeReviewRequest() -> Bool {
        let now = services.now()
        var local = services.localState.load()
        var history = local.review ?? ReviewHistory()
        let version = Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? ""
        let day = calendar.day(of: now)
        let context = ReviewContext(
            isSuppressed: ReviewPolicy.isSuppressed(arguments: ProcessInfo.processInfo.arguments),
            onboardingDone: settings.onboardingDone, isExample: isExample,
            isRunning: run.isActive || run.finished != nil,
            secondsSinceLaunch: now.timeIntervalSince(launchedAt),
            secondsSinceWin: lastWinAt.map { now.timeIntervalSince($0) },
            secondsSincePaywall: paywallsOnScreen > 0 ? 0 : lastPaywallAt.map { now.timeIntervalSince($0) })
        guard ReviewPolicy().shouldAsk(history, version: version, day: day, context: context) else { return false }
        history.recordPrompt(version: version, day: day)
        local.review = history
        services.localState.save(local)
        lastWinAt = nil
        return true
    }

    // MARK: Run

    /// The feats a run would pass, in order. A different chain every run.
    func runChain(activity: RunActivity, targetFeatID: String? = nil) async -> [ChainLink] {
        await start()
        if options.isDemo || options.simulatedRun, targetFeatID == nil { return DemoData.chain(from: catalog) }
        let recent = ((try? await services.store.runs()) ?? []).prefix(2).flatMap { $0.hits.map(\.featID) }
        let builder = ChainBuilder(
            seed: options.seed ?? UInt64.random(in: .min ... .max), excludedKinds: settings.excludedKinds,
            recentFeatIDs: Set(recent), metrics: usesWheelchair ? [.distance, .wheelchairDistance] : [.distance])
        return builder.chain(
            from: catalog.feats, target: isAllowed(.targetFeat) ? targetFeatID : nil,
            region: Locale.current.region?.identifier)
    }

    /// Starts a run or walk. A target feat needs Pro and is otherwise ignored. Asks for location and
    /// motion the first time.
    func startRun(activity: RunActivity, targetFeatID: String? = nil) async {
        await start()
        guard !run.isActive else { return }
        let target = isAllowed(.targetFeat) ? targetFeatID : nil
        let chain = await runChain(activity: activity, targetFeatID: target)
        #if os(iOS) || os(watchOS)
        if let recorder = services.recorder as? HealthWorkoutRecorder { await recorder.setUsesWheelchair(usesWheelchair) }
        #endif
        await run.start(chain: chain, activity: activity, targetFeatID: target)
    }

    private func connectRun() {
        run.persist = { [weak self] state in
            guard let self else { return }
            var local = self.services.localState.load()
            local.activeRun = state
            self.services.localState.save(local)
        }
        run.onEvent = { [weak self] event, state in self?.runEvent(event, state) }
        run.onChange = { [weak self] state in self?.runChanged(state) }
        run.onFinish = { [weak self] record in await self?.saveRun(record) }
    }

    private func runEvent(_ event: RunEvent, _ state: RunState) {
        #if os(iOS) || os(watchOS)
        if case .countdownEntered(let featID, let remaining) = event, settings.spokenCountdownEnabled,
            isAllowed(.spokenCountdown) {
            let distance = FactumFormat.countdown(remaining, units: settings.units, spoken: true)
            speech.speak(L10n.string("system.spoken.countdown", distance, L10n.string(FeatKeys.name(featID))))
        }
        #endif
        #if os(iOS)
        let content = RunLiveActivityController.contentState(for: state, now: services.now())
        switch event {
        case .started:
            Task { await RunLiveActivityController.start(content, isWalk: state.activity == .walk) }
        case .ended:
            Task { await RunLiveActivityController.endAll() }
        case .paused, .resumed, .hit, .countdownEntered:
            lastActivityUpdate = services.now()
            Task { await RunLiveActivityController.update(content) }
        }
        #endif
    }

    private func runChanged(_ state: RunState) {
        #if os(iOS)
        // The Live Activity has a budget: a few seconds between plain distance updates.
        let now = services.now()
        guard state.phase == .running,
            state.display != lastActivityDisplay || now.timeIntervalSince(lastActivityUpdate) >= 5
        else { return }
        lastActivityUpdate = now
        lastActivityDisplay = state.display
        let content = RunLiveActivityController.contentState(for: state, now: now)
        Task { await RunLiveActivityController.update(content) }
        #endif
    }

    private func saveRun(_ record: RunRecord) async {
        #if os(iOS)
        await RunLiveActivityController.endAll()
        #endif
        // A tap on Start followed straight by End is not a run.
        guard record.metres >= 10 || !record.hits.isEmpty else { return }
        // A run recovered after a crash has no route. It must not replace one already stored.
        var isStored = false
        if record.route.isEmpty {
            isStored = ((try? await services.store.runs()) ?? []).contains { $0.id == record.id }
        }
        if !isStored { try? await services.store.save(record) }
        for hit in record.hits {
            let day = options.today ?? (options.isDemo ? today : calendar.day(of: hit.date))
            let entry = CollectionEntry(
                id: CollectionLogic.entryID(itemID: hit.featID, periodStart: day, window: .run),
                itemID: hit.featID, day: day, window: .run, metres: hit.metres)
            let existing = (try? await services.store.collection()) ?? []
            if !existing.contains(where: { $0.id == entry.id }) { try? await services.store.add(entry) }
        }
        await reloadCollectionNow()
    }

    // MARK: Watch

    #if os(iOS) || os(watchOS)
    private func connectWatch() {
        let sync = WatchSync(
            onReceive: { [weak self] data in Task { @MainActor in await self?.receive(data) } },
            // Whatever was ready before the session was.
            onActivated: { [weak self] in Task { @MainActor in self?.sendToWatch() } })
        sync.activate()
        watchSync = sync
    }
    #endif

    /// iPhone to Watch only: the same seed and the same card for today.
    private func sendToWatch() {
        #if os(iOS)
        guard !isExample else { return }
        let resetAt = services.localState.load().resetAt
        watchSync?.send(SyncPayload(settings: settings, todayRecap: todayState.recap, resetAt: resetAt))
        #endif
    }

    private func receive(_ data: Data) async {
        #if os(watchOS)
        await start()
        guard let payload = try? JSONDecoder().decode(SyncPayload.self, from: data) else { return }
        if let resetAt = payload.resetAt, payload.asksForReset(after: services.localState.load().resetAt) {
            await deleteWatchData(before: resetAt)
        }
        if let recap = payload.todayRecap, !isExample { try? await services.store.save(recap) }
        let merged = payload.merged(into: settings)
        if merged != settings {
            settings = merged
            try? await services.store.save(merged)
            await applyWheelchair()
        }
        // Nothing is drawn from the deck while nobody is looking.
        if sceneActive { await loadToday() } else { await updateInBackground() }
        #endif
    }

    #if os(watchOS)
    /// "Delete All Data" was used on the iPhone at `date`. A run recorded here since then stays, and
    /// so does a run in progress.
    private func deleteWatchData(before date: Date) async {
        let local = services.localState.load()
        var cleared = local.reset(at: date)
        cleared.activeRun = local.activeRun
        // Saved before the first await, so the same delete is not started twice.
        services.localState.save(cleared)
        let later = ((try? await services.store.runs()) ?? []).filter { $0.startedAt > date }
        try? await services.store.deleteAll()
        var fresh = UserSettings()
        fresh.onboardingDone = settings.onboardingDone
        settings = fresh
        try? await services.store.save(fresh)
        for record in later { await saveRun(record) }
        if let finished = run.finished, finished.startedAt <= date { run.dismissSummary() }
        shared.setTodaySummary(nil)
        reloadWidgets()
        todayState = .loading
        revealPending = false
        await applyWheelchair()
        await reloadCollectionNow()
    }
    #endif
}

/// Carries a notification tap, which can arrive on any thread, to the model.
@MainActor
private final class TapRelay {
    var handler: ((RecapType, Date) -> Void)?

    nonisolated func send(_ recap: RecapType, _ date: Date) {
        Task { @MainActor in self.handler?(recap, date) }
    }
}
