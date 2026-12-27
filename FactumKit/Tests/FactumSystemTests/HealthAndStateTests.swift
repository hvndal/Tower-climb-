import FactumCore
import Foundation
import Testing

import FactumRun
@testable import FactumSystem

@Suite struct HealthSnapshotTests {
    let week = ActivityPeriod.week(containing: Fixtures.today, calendar: Fixtures.calendar)

    func readings() -> HealthReadings {
        var readings = HealthReadings()
        readings.walkingRunningMetres = [week.first: 4000, week.first.adding(days: 1): 5200.5, week.first.adding(days: -1): 999]
        readings.steps = [week.first: 5000.9]
        readings.flights = [week.first: 8, week.first.adding(days: 1): 16]
        readings.wheelchairMetres = [week.first: 1000]
        readings.pushes = [week.first: 700]
        readings.hourMetres = [8: 3000, 18: 6200.5]
        readings.hourSteps = [8: 3900]
        return readings
    }

    @Test func sumsOnlyThePeriodAndKeepsEveryDay() {
        let snapshot = HealthSnapshotBuilder.snapshot(period: week, readings: readings(), usesWheelchair: false)
        #expect(snapshot.walkingRunningMetres == 9200.5)
        #expect(snapshot.days.count == 7)
        #expect(snapshot.steps == 5000)
        #expect(snapshot.flightsClimbed == 24)
        #expect(snapshot.wheelchairPushes == 0)
        #expect(snapshot.hours.map(\.hour) == [8, 18])
        #expect(snapshot.hours.first?.steps == 3900)
    }

    @Test func wheelchairUsersGetPushesAndNoSteps() {
        let snapshot = HealthSnapshotBuilder.snapshot(period: week, readings: readings(), usesWheelchair: true)
        #expect(snapshot.headlineMetres == 1000)
        #expect(snapshot.wheelchairPushes == 700)
        #expect(snapshot.steps == 0)
        #expect(snapshot.flightsClimbed == 0)
    }

    @Test func overrideFromSettingsRemovesWhatDoesNotApply() {
        let plain = HealthSnapshotBuilder.snapshot(period: week, readings: readings(), usesWheelchair: false)
        let chair = HealthSnapshotBuilder.applying(wheelchair: true, to: plain)
        #expect(chair.usesWheelchair)
        #expect(chair.steps == 0 && chair.flightsClimbed == 0)
        #expect(chair.days.allSatisfy { $0.steps == 0 && $0.flightsClimbed == 0 })
    }

    @Test func bestDayIgnoresEmptyDays() {
        #expect(HealthSnapshotBuilder.bestDay([:]) == nil)
        #expect(HealthSnapshotBuilder.bestDay([week.first: 0]) == nil)
        #expect(HealthSnapshotBuilder.bestDay([week.first: 100, week.last: 300]) == week.last)
    }

    @Test func timeZoneChangeHidesOnlyTheAffectedPeriods() {
        var state = LocalState()
        state.observe(timeZone: "Europe/Paris", on: week.first.adding(days: -10))
        state.observe(timeZone: "Europe/Paris", on: week.first)
        #expect(!state.timeZoneChanged(in: week))
        state.observe(timeZone: "Asia/Tokyo", on: week.first.adding(days: 2))
        #expect(state.timeZoneChanged(in: week))
        #expect(state.timeZoneChanged(in: .day(week.first.adding(days: 2))))
        #expect(!state.timeZoneChanged(in: .day(week.first.adding(days: 1))))
        #expect(!state.timeZoneChanged(in: .day(week.first.adding(days: 3))))
        #expect(state.timeZones.count == 2)
    }

    @Test func localStateSurvivesARoundTrip() throws {
        var state = LocalState(revealedKey: "day|x", confirmedRecapIDs: ["day-2026-12-22"])
        state.observe(timeZone: "GMT", on: Fixtures.today)
        let data = try JSONEncoder().encode(state)
        #expect(try JSONDecoder().decode(LocalState.self, from: data) == state)
    }

    @Test func deletingEverythingKeepsOnlyWhatWasAskedAndWhen() throws {
        var history = ReviewHistory()
        _ = history.recordWin("a")
        let state = LocalState(revealedKey: "day|x", review: history, tappedNoticeDay: Fixtures.today)
        let date = Fixtures.date(Fixtures.today, hour: 9)
        let cleared = state.reset(at: date)
        #expect(cleared == LocalState(review: history, resetAt: date))
        #expect(try JSONDecoder().decode(LocalState.self, from: JSONEncoder().encode(cleared)) == cleared)
    }
}

@Suite struct PurchaseTests {
    let now = Fixtures.date(Fixtures.today, hour: 12)

    @Test func entitlementComesFromALiveSubscription() {
        let later = now.addingTimeInterval(86_400)
        let earlier = now.addingTimeInterval(-86_400)
        func resolve(_ records: [SubscriptionRecord]) -> Entitlement { EntitlementResolver.resolve(records, now: now) }

        #expect(resolve([]) == .free)
        #expect(resolve([SubscriptionRecord(productID: "tech.mander.factum.pro.yearly", expiresAt: later, isTrial: true)])
            == Entitlement(plan: .yearly, expiresAt: later, isTrial: true))
        #expect(resolve([SubscriptionRecord(productID: "tech.mander.factum.pro.monthly", expiresAt: earlier)]) == .free)
        #expect(resolve([SubscriptionRecord(productID: "tech.mander.factum.pro.monthly", expiresAt: later, revokedAt: earlier)]) == .free)
        #expect(resolve([SubscriptionRecord(productID: "tech.mander.factum.pro.monthly", expiresAt: later, isUpgraded: true)]) == .free)
        #expect(resolve([SubscriptionRecord(productID: "someone.else", expiresAt: later)]) == .free)
        let grace = resolve([SubscriptionRecord(productID: "tech.mander.factum.pro.monthly", expiresAt: earlier, isInGracePeriod: true)])
        #expect(grace.isPro(at: now) && grace.isInGracePeriod)
    }

    @Test func savingsAreWorkedOutFromThePrices() {
        let offers = PaywallPricing.demoOffers
        #expect(offers.map(\.plan) == [.monthly, .sixMonths, .yearly])
        #expect(offers.map(\.savingPercent) == [nil, 44, 58])
        #expect(offers.map(\.trialDays) == [nil, nil, 7])
        #expect(PaywallPricing.savingPercent(price: 10, plan: .yearly, monthlyPrice: nil) == nil)
        #expect(PaywallPricing.savingPercent(price: 100, plan: .yearly, monthlyPrice: 5) == nil)
    }

    @Test func syncCarriesChoicesButNotTheWatchesOwnState() throws {
        let phone = UserSettings(units: .imperial, wheelchairOverride: true, name: "Sam", installSeed: 42, onboardingDone: true)
        let data = try JSONEncoder().encode(SyncPayload(settings: phone, todayRecap: ExampleData.dayRecap()))
        let payload = try JSONDecoder().decode(SyncPayload.self, from: data)
        let merged = payload.merged(into: UserSettings(installSeed: 7, revealCount: 2))
        #expect(merged.installSeed == 42 && merged.units == .imperial && merged.wheelchairOverride == true)
        #expect(merged.revealCount == 2 && !merged.onboardingDone)
        #expect(payload.todayRecap == ExampleData.dayRecap())
    }

    @Test func theWatchDeletesOnceForEachDeleteOnTheIPhone() throws {
        let date = now.addingTimeInterval(0.25)
        let sent = SyncPayload(settings: UserSettings(), todayRecap: nil, resetAt: date)
        let payload = try JSONDecoder().decode(SyncPayload.self, from: JSONEncoder().encode(sent))
        #expect(payload.asksForReset(after: nil))
        #expect(payload.asksForReset(after: date.addingTimeInterval(-60)))
        #expect(!payload.asksForReset(after: payload.resetAt))
        #expect(!SyncPayload(settings: UserSettings(), todayRecap: nil).asksForReset(after: nil))
    }
}
