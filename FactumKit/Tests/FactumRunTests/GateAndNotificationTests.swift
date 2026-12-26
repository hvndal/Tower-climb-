import FactumCore
import Foundation
import Testing

@testable import FactumRun

@Suite struct FeatureGateTests {
    let gate = FeatureGate()
    let now = Fixture.start
    var pro: Entitlement { Entitlement(plan: .yearly, expiresAt: now.addingTimeInterval(86_400)) }
    var expired: Entitlement { Entitlement(plan: .yearly, expiresAt: now.addingTimeInterval(-1)) }

    @Test(arguments: ProFeature.allCases)
    func proFeaturesNeedPro(feature: ProFeature) {
        #expect(!gate.isAllowed(feature, entitlement: .free, now: now))
        #expect(!gate.isAllowed(feature, entitlement: expired, now: now))
        #expect(gate.isAllowed(feature, entitlement: pro, now: now))
        #expect(gate.isAllowed(feature, entitlement: Entitlement(plan: .monthly, expiresAt: now.addingTimeInterval(-1), isInGracePeriod: true), now: now))
    }

    @Test func dayWeekAndRunsAreFree() {
        for window in [PeriodKind.day, .week, .run] {
            #expect(gate.isAllowed(window: window, entitlement: .free, now: now))
        }
        for window in [PeriodKind.month, .year] {
            #expect(!gate.isAllowed(window: window, entitlement: .free, now: now))
            #expect(gate.isAllowed(window: window, entitlement: pro, now: now))
        }
    }

    @Test func thePaywallNeverComesBeforeAValueOrDuringARun() {
        func shows(_ trigger: PaywallTrigger, _ reveals: Int, running: Bool = false, _ entitlement: Entitlement = .free) -> Bool {
            gate.shouldShowPaywall(trigger, entitlement: entitlement, revealCount: reveals, isRunning: running, now: now)
        }
        #expect(!shows(.proFeature(.targetFeat), 0))
        #expect(shows(.proFeature(.targetFeat), 1))
        #expect(!shows(.proFeature(.targetFeat), 5, running: true))
        #expect(!shows(.proFeature(.targetFeat), 5, pro))
        #expect((1...6).map { shows(.afterReveal(revealCount: $0), $0) } == [false, false, true, false, false, false])
        #expect(!shows(.afterReveal(revealCount: 3), 3, running: true))
    }

    @Test func freeHistoryIsThirtyDaysAndNothingIsRemoved() {
        let today = DayStamp(year: 2026, month: 3, day: 15)
        let days = (0..<90).map { today.adding(days: -$0) }
        let shown = gate.visible(days, day: { $0 }, today: today, entitlement: .free, now: now)
        #expect(shown == Array(days.prefix(30)))
        #expect(days.count == 90)
        #expect(gate.visible(days, day: { $0 }, today: today, entitlement: pro, now: now) == days)
        // A lapsed subscriber sees thirty days again, and everything again after resubscribing.
        #expect(gate.visible(days, day: { $0 }, today: today, entitlement: expired, now: now).count == 30)
        #expect(gate.isVisible(today.adding(days: 1), today: today, entitlement: .free, now: now))
    }
}

@Suite struct NotificationDeciderTests {
    let decider = NotificationDecider()
    /// Tuesday; the week starts on Monday.
    let tuesday = DayStamp(year: 2026, month: 12, day: 22)
    let sunday = DayStamp(year: 2026, month: 12, day: 27)

    private func context(
        _ day: DayStamp? = nil, metres: Double = 5200, enabled: Bool = true, paused: Bool = false,
        scheduled: Bool = false, opened: Bool = false, now: TimeOfDay? = nil, firstWeekday: Int = 2, seed: UInt64 = 3
    ) -> NotificationContext {
        NotificationContext(
            today: day ?? tuesday, todayMetres: metres, calendar: CalendarContext(firstWeekday: firstWeekday),
            settings: UserSettings(notificationsEnabled: enabled, notificationTime: TimeOfDay(hour: 19, minute: 30), recapsPaused: paused, installSeed: seed),
            alreadyScheduledToday: scheduled, openedRecapToday: opened, now: now
        )
    }

    private func recap(_ decision: NotificationDecision) -> RecapType? {
        if case .schedule(let recap, _, _) = decision { recap } else { nil }
    }

    @Test func aDayWithMovementGetsOneNotificationAtTheChosenTime() {
        guard case .schedule(let recap, let time, let variant) = decider.decide(context()) else {
            Issue.record("nothing scheduled")
            return
        }
        #expect(recap == .day)
        #expect(time == TimeOfDay(hour: 19, minute: 30))
        #expect((0..<8).contains(variant))
        #expect(decider.decide(context(scheduled: true)) == .none)
    }

    @Test func nothingWithoutAReason() {
        #expect(decider.decide(context(metres: 0)) == .none)
        #expect(decider.decide(context(metres: 99.9)) == .none)
        #expect(recap(decider.decide(context(metres: 100))) == .day)
        #expect(decider.decide(context(metres: 160_000)) == .none)
        #expect(decider.decide(context(enabled: false)) == .none)
        #expect(decider.decide(context(paused: true)) == .none)
        #expect(decider.decide(context(opened: true)) == .none)
    }

    @Test func theWeeksLastDayBringsTheWeekInstead() {
        #expect(recap(decider.decide(context(sunday))) == .week)
        // A week starting on Sunday ends on Saturday.
        #expect(recap(decider.decide(context(sunday, firstWeekday: 1))) == .day)
        #expect(recap(decider.decide(context(sunday.adding(days: -1), firstWeekday: 1))) == .week)
    }

    @Test func nothingIsScheduledForATimeAlreadyGone() {
        #expect(recap(decider.decide(context(now: TimeOfDay(hour: 19, minute: 29)))) == .day)
        #expect(decider.decide(context(now: TimeOfDay(hour: 19, minute: 30))) == .none)
        #expect(decider.decide(context(now: TimeOfDay(hour: 23, minute: 0))) == .none)
    }

    @Test func theLineVariesFromDayToDay() {
        let variants = (0..<8).compactMap { offset -> Int? in
            if case .schedule(_, _, let variant) = decider.decide(context(tuesday.adding(days: offset))) { variant } else { nil }
        }
        #expect(Set(variants).count == 8)
        #expect(decider.decide(context(seed: .max)) != .none)
    }

    /// While the phone is locked Health cannot be read. A background wake then reads nothing, so
    /// nothing is scheduled; there is no repeating alarm that could fire on an empty day.
    @Test func aLockedPhoneSchedulesNothing() async throws {
        let calendar = CalendarContext()
        func wake(_ health: any HealthDataSource, scheduled: Bool) async -> NotificationDecision {
            let metres = (try? await health.snapshot(for: .day(tuesday), calendar: calendar))?.walkingRunningMetres ?? 0
            return decider.decide(context(metres: metres, scheduled: scheduled))
        }
        #expect(await wake(UnavailableHealthDataSource(), scheduled: false) == .none)
        #expect(await wake(UnavailableHealthDataSource(), scheduled: false) == .none)
        // Unlocked later the same day.
        #expect(recap(await wake(FakeHealthDataSource(), scheduled: false)) == .day)
        #expect(await wake(FakeHealthDataSource(), scheduled: true) == .none)
    }
}
