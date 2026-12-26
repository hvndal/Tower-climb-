import FactumCore
import FactumSystem
import Foundation
import StoreKit
import StoreKitTest
import Testing

@testable import Factum

/// Factum Pro against the local StoreKit configuration. There is one test environment for the whole
/// process, so these run one at a time.
@MainActor
@Suite(.serialized)
struct PurchaseTests {
    private let session: SKTestSession
    private let source = StoreKitEntitlementSource()

    private static let monthly = ProPlan.monthly.productID
    private static let sixMonths = ProPlan.sixMonths.productID
    private static let yearly = ProPlan.yearly.productID

    init() throws {
        session = try SKTestSession(configurationFileNamed: "Factum")
        Self.clean(session)
    }

    private static func clean(_ session: SKTestSession) {
        session.resetToDefaultState()
        session.disableDialogs = true
        session.clearTransactions()
        session.timeRate = .realTime
    }

    // MARK: Helpers

    /// StoreKit delivers changes a moment after they happen.
    private func eventually(seconds: Double = 15, _ condition: () async -> Bool) async -> Bool {
        let end = ContinuousClock.now + .seconds(seconds)
        while ContinuousClock.now < end {
            if await condition() { return true }
            try? await Task.sleep(for: .milliseconds(200))
        }
        return await condition()
    }

    private func expectEventually(
        seconds: Double = 15, sourceLocation: SourceLocation = #_sourceLocation, _ condition: () async -> Bool
    ) async {
        let met = await eventually(seconds: seconds, condition)
        #expect(met, sourceLocation: sourceLocation)
    }

    private func buy(_ productID: String) async throws {
        _ = try await session.buyProduct(identifier: productID)
        await expectEventually { await source.current().plan?.productID == productID }
    }

    private func latestTransaction(_ productID: String) -> SKTestTransaction? {
        session.allTransactions().filter { $0.productIdentifier == productID }.max { $0.identifier < $1.identifier }
    }

    /// The app model with real StoreKit entitlements and everything else in memory.
    private func appModel(
        store: InMemoryFactumStore = InMemoryFactumStore(),
        notifications: RecordingNotificationScheduler = RecordingNotificationScheduler()
    ) -> AppModel {
        let options = LaunchOptions(arguments: ["-factum.today", "2026-12-22"])
        var services = AppServices.demo(options: options)
        services.store = store
        services.entitlements = StoreKitEntitlementSource()
        services.notifications = notifications
        // Its own defaults, so tests running beside this one see nothing of it.
        services.shared = SharedStore(suiteName: "app.factum.tests.purchases")
        return AppModel(options: options, services: services)
    }

    // MARK: Prices

    @Test func offersCarryTheStorePricesAndComputedSavings() async throws {
        let offers = await StoreKitProducts().offers()
        #expect(offers.map(\.plan) == [.monthly, .sixMonths, .yearly])
        let prices = offers.map { NSDecimalNumber(decimal: $0.price).doubleValue }
        #expect(zip(prices, [5.99, 19.99, 29.99]).allSatisfy { abs($0 - $1) < 0.001 })
        #expect(offers.map(\.savingPercent) == [nil, 44, 58])
        // Only the yearly plan has a trial.
        #expect(offers.map(\.trialDays) == [nil, nil, 7])
    }

    struct Market: Sendable, CustomTestStringConvertible {
        var file: String
        var storefront: String
        var locale: String
        var currency: String
        var prices: [Double]
        var savings: [Int?]
        var testDescription: String { storefront }
    }

    @Test(.timeLimit(.minutes(2)), arguments: [
        Market(
            file: "Factum-JPN", storefront: "JPN", locale: "ja_JP", currency: "JPY",
            prices: [1000, 3000, 5000], savings: [nil, 50, 58]),
        Market(
            file: "Factum-BRA", storefront: "BRA", locale: "pt_BR", currency: "BRL",
            prices: [19.9, 59.9, 99.9], savings: [nil, 49, 58]),
    ])
    func japaneseAndBrazilianPrices(_ market: Market) async throws {
        let local = try SKTestSession(configurationFileNamed: market.file)
        Self.clean(local)
        local.storefront = market.storefront
        local.locale = Locale(identifier: market.locale)
        // Put the US settings back for the next test.
        defer { Self.clean(session) }

        let products = StoreKitProducts()
        var offers: [ProOffer] = []
        await expectEventually(seconds: 30) {
            offers = await products.offers()
            let prices = offers.map { NSDecimalNumber(decimal: $0.price).doubleValue }
            return prices.count == 3 && zip(prices, market.prices).allSatisfy { abs($0 - $1) < 0.001 }
        }
        #expect(offers.map(\.savingPercent) == market.savings)
        let product = try #require(await products.product(.yearly))
        #expect(product.priceFormatStyle.currencyCode == market.currency)
        #expect(PaywallPlans(offers: offers).preselected == .yearly)
    }

    // MARK: Buying

    @Test func purchaseGivesPro() async throws {
        #expect(await source.current() == .free)
        try await buy(Self.sixMonths)
        let entitlement = await source.current()
        #expect(entitlement.isPro(at: Date()))
        #expect(!entitlement.isTrial)
    }

    /// The same calls the app model makes, with the system purchase.
    @Test(.timeLimit(.minutes(1))) func buyingAProductTheWayTheAppDoes() async throws {
        let products = StoreKitProducts()
        let product = try #require(await products.product(.monthly))
        let outcome = await products.complete(try await product.purchase())
        #expect(outcome == .success)
        await expectEventually { await source.current().plan == .monthly }
    }

    @Test func yearlyStartsWithASevenDayTrialOnce() async throws {
        try await buy(Self.yearly)
        let entitlement = await source.current()
        #expect(entitlement.isTrial)
        let days = try #require(entitlement.expiresAt).timeIntervalSinceNow / 86_400
        #expect(days > 6 && days < 7.1)
        // Used up: the store offers no second trial.
        await expectEventually {
            await StoreKitProducts().offers().first { $0.plan == .yearly }.map { $0.trialDays == nil } ?? false
        }
    }

    @Test func trialReminderIsSetTwoDaysBeforeItEnds() async throws {
        let notifications = RecordingNotificationScheduler(status: .authorized)
        let model = appModel(notifications: notifications)
        try await buy(Self.yearly)
        await expectEventually {
            await model.refresh()
            return await notifications.pending[NoticeID.trial] != nil
        }
        let notice = try #require(await notifications.pending[NoticeID.trial])
        let ends = try #require(model.entitlement.expiresAt)
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = model.calendar.timeZone
        let fires = try #require(calendar.date(from: notice.fireAt))
        #expect(abs(fires.timeIntervalSince(ends) + 2 * 86_400) < 61)
    }

    // MARK: Life of a subscription

    @Test func renewalKeepsPro() async throws {
        try await buy(Self.monthly)
        try session.forceRenewalOfSubscription(productIdentifier: Self.monthly)
        await expectEventually {
            session.allTransactions().filter { $0.productIdentifier == Self.monthly }.count >= 2
        }
        #expect(await source.current().isPro(at: Date()))
    }

    @Test func expiryEndsPro() async throws {
        try await buy(Self.monthly)
        try session.expireSubscription(productIdentifier: Self.monthly)
        await expectEventually { await source.current() == .free }
    }

    @Test func refundEndsPro() async throws {
        try await buy(Self.yearly)
        let transaction = try #require(latestTransaction(Self.yearly))
        try session.refundTransaction(identifier: transaction.identifier)
        await expectEventually { await source.current() == .free }
    }

    @Test(.timeLimit(.minutes(4))) func billingGracePeriodKeepsProUntilBillingIsFixed() async throws {
        // Renewals every 30 seconds, so the grace period lasts 30 seconds too.
        session.timeRate = .oneRenewalEveryThirtySeconds
        session.billingGracePeriodIsEnabled = true
        session.shouldEnterBillingRetryOnRenewal = true
        try await buy(Self.monthly)
        try session.forceRenewalOfSubscription(productIdentifier: Self.monthly)
        await expectEventually(seconds: 90) { await source.current().isInGracePeriod }
        #expect(await source.current().isPro(at: Date()))

        session.shouldEnterBillingRetryOnRenewal = false
        let transaction = try #require(latestTransaction(Self.monthly))
        try session.resolveIssueForTransaction(identifier: transaction.identifier)
        await expectEventually(seconds: 90) {
            let entitlement = await source.current()
            return !entitlement.isInGracePeriod && entitlement.isPro(at: Date())
        }
    }

    @Test func changingPlanTakesEffectByTheNextRenewal() async throws {
        try await buy(Self.monthly)
        _ = try await session.buyProduct(identifier: Self.yearly)
        // Same level but another length: the change may wait for the renewal.
        let changedAtOnce = await eventually(seconds: 3) { await source.current().plan == .yearly }
        if !changedAtOnce {
            try session.forceRenewalOfSubscription(productIdentifier: Self.monthly)
        }
        await expectEventually { await source.current().plan == .yearly }
    }

    // MARK: Restore and offline

    @Test(.timeLimit(.minutes(1))) func restoreFindsAnEarlierPurchase() async throws {
        try await buy(Self.sixMonths)
        let model = appModel()
        #expect(await model.restorePurchases())
        #expect(model.entitlement.plan == .sixMonths)
    }

    @Test func offlineThereAreNoPricesButProStays() async throws {
        try await buy(Self.monthly)
        let offline = StoreKitError.networkError(URLError(.notConnectedToInternet))
        try await session.setSimulatedError(SKTestFailures.LoadProducts.generic(offline), forAPI: .loadProducts)
        try await session.setSimulatedError(SKTestFailures.AppStoreSync.generic(offline), forAPI: .appStoreSync)
        #expect(await StoreKitProducts().offers().isEmpty)
        #expect(await StoreKitProducts().restore() == false)
        #expect(await source.current().isPro(at: Date()))
    }

    // MARK: When Pro ends

    @Test func olderItemsAreHiddenNotDeletedWhenProEnds() async throws {
        let store = InMemoryFactumStore()
        let today = DayStamp(year: 2026, month: 12, day: 22)
        for age in [2, 45] {
            try await store.add(
                CollectionEntry(itemID: "golden_gate_length", day: today.adding(days: -age), window: .day, metres: 2737))
        }
        let model = appModel(store: store)
        await model.refresh()
        #expect(model.collection.count == 1)
        #expect(model.lockedCollectionCount == 1)

        try await buy(Self.monthly)
        await expectEventually {
            await model.refresh()
            return model.collection.count == 2
        }

        try session.expireSubscription(productIdentifier: Self.monthly)
        await expectEventually {
            await model.refresh()
            return model.collection.count == 1
        }
        #expect(try await store.collection().count == 2)
    }
}
