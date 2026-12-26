import FactumCore
import FactumRun
import Foundation
import Testing

@testable import FactumSystem

@Suite struct RecapNotificationTests {
    let planner = RecapNotificationPlanner()

    func context(metres: Double = 4000, day: DayStamp = Fixtures.today, scheduled: Bool = false) -> NotificationContext {
        NotificationContext(
            today: day, todayMetres: metres, calendar: Fixtures.calendar,
            settings: UserSettings(notificationsEnabled: true, installSeed: 3), alreadyScheduledToday: scheduled,
            openedRecapToday: false, now: TimeOfDay(hour: 9, minute: 0))
    }

    @Test func oneNoticeTonightOnlyAfterRealMovement() {
        let notice = planner.notice(context()) { $0 }
        #expect(notice?.id == NoticeID.recap)
        #expect(notice?.body.hasPrefix("notify.day.") == true)
        #expect(notice?.fireAt.day == 22 && notice?.fireAt.hour == 19)
        // A locked phone reads nothing.
        #expect(planner.notice(context(metres: 0)) { $0 } == nil)
        #expect(planner.notice(context(scheduled: true)) { $0 } == nil)
    }

    @Test func theWeekReplacesTheDayOnItsLastEvening() {
        let sunday = Fixtures.calendar.weekStart(containing: Fixtures.today).adding(days: 6)
        let notice = planner.notice(context(day: sunday)) { $0 }
        #expect(notice?.recap == .week)
        #expect(notice?.body.hasPrefix("notify.week.") == true)
    }

    @Test func theTrialReminderComesTwoDaysBefore() {
        let now = Fixtures.date(Fixtures.today, hour: 10)
        let trial = Entitlement(plan: .yearly, expiresAt: now.addingTimeInterval(7 * 86_400), isTrial: true)
        let notice = RecapNotificationPlanner.trialNotice(trial, now: now, timeZone: .gmt, body: "x")
        #expect(notice?.fireAt.day == 27 && notice?.fireAt.hour == 10)
        #expect(RecapNotificationPlanner.trialNotice(.free, now: now, timeZone: .gmt, body: "x") == nil)
        let ending = Entitlement(plan: .yearly, expiresAt: now.addingTimeInterval(86_400), isTrial: true)
        #expect(RecapNotificationPlanner.trialNotice(ending, now: now, timeZone: .gmt, body: "x") == nil)
    }
}
