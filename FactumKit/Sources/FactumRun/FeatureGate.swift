import FactumCore
import Foundation

/// What is free and what needs Pro. It only decides what to show: nothing is ever deleted.
public struct FeatureGate: FeatureGating, Sendable {
    /// Days of history the free plan shows, today included.
    public static let freeHistoryDays = 30
    /// The paywall follows this reveal, once.
    public static let paywallRevealCount = 3

    public init() {}

    /// Every `ProFeature` needs Pro. Free things have no case.
    public func isAllowed(_ feature: ProFeature, entitlement: Entitlement, now: Date) -> Bool {
        entitlement.isPro(at: now)
    }

    /// Today, this week and runs are free; month and year need Pro.
    public func isAllowed(window: PeriodKind, entitlement: Entitlement, now: Date) -> Bool {
        switch window {
        case .day, .week, .run: true
        case .month, .year: isAllowed(.monthAndYearFeats, entitlement: entitlement, now: now)
        }
    }

    public func shouldShowPaywall(_ trigger: PaywallTrigger, entitlement: Entitlement, revealCount: Int, isRunning: Bool, now: Date) -> Bool {
        guard !isRunning, revealCount > 0, !entitlement.isPro(at: now) else { return false }
        switch trigger {
        case .afterReveal(let count): return count == Self.paywallRevealCount
        case .proFeature: return true
        }
    }

    /// For Collection entries, runs and stored recaps (use the recap period's last day).
    public func isVisible(_ day: DayStamp, today: DayStamp, entitlement: Entitlement, now: Date) -> Bool {
        entitlement.isPro(at: now) || today.dayNumber - day.dayNumber < Self.freeHistoryDays
    }

    /// The items to show. The stored list is left as it is.
    public func visible<Item>(_ items: [Item], day: (Item) -> DayStamp, today: DayStamp, entitlement: Entitlement, now: Date) -> [Item] {
        items.filter { isVisible(day($0), today: today, entitlement: entitlement, now: now) }
    }
}
