import Foundation

// Implemented in FactumRun.

public protocol ChainBuilding: Sendable {
    /// Feats in the order they will be passed. `target` must be in the result when given.
    func chain(from feats: [Feat], target: String?, region: String?) -> [ChainLink]
}

/// Turns raw GPS samples into trustworthy distance: drops invalid, stale, inaccurate and jumping points.
public protocol DistanceFiltering: Sendable {
    /// Returns the metres this sample adds (0 when rejected).
    mutating func add(_ sample: LocationSample) -> Double
    /// After a resume the next accepted sample adds no distance.
    mutating func breakSegment()
}

/// The live run state machine. It never reads a clock: every call carries the time.
public protocol RunTracking: Sendable {
    var state: RunState { get }
    mutating func start(at date: Date) -> [RunEvent]
    mutating func add(_ sample: LocationSample) -> [RunEvent]
    /// Step based distance, used when there is no GPS.
    mutating func add(_ sample: StepDistanceSample) -> [RunEvent]
    /// Advances time, for elapsed and for ending the hit display.
    mutating func tick(at date: Date) -> [RunEvent]
    mutating func pause(at date: Date) -> [RunEvent]
    mutating func resume(at date: Date) -> [RunEvent]
    mutating func end(at date: Date) -> [RunEvent]
}

public enum PaywallTrigger: Hashable, Sendable {
    case afterReveal(revealCount: Int)
    case proFeature(ProFeature)
}

public protocol FeatureGating: Sendable {
    func isAllowed(_ feature: ProFeature, entitlement: Entitlement, now: Date) -> Bool
    /// Never before the first reveal and never during a run.
    func shouldShowPaywall(_ trigger: PaywallTrigger, entitlement: Entitlement, revealCount: Int, isRunning: Bool, now: Date) -> Bool
    /// Free users see the last 30 days of the Collection.
    func isVisible(_ day: DayStamp, today: DayStamp, entitlement: Entitlement, now: Date) -> Bool
}

public struct NotificationContext: Hashable, Sendable {
    public var today: DayStamp
    public var todayMetres: Double
    public var calendar: CalendarContext
    public var settings: UserSettings
    public var alreadyScheduledToday: Bool
    public var openedRecapToday: Bool
    /// The time of day of the read. When given, nothing is scheduled for a time already passed.
    public var now: TimeOfDay?

    public init(today: DayStamp, todayMetres: Double, calendar: CalendarContext, settings: UserSettings, alreadyScheduledToday: Bool, openedRecapToday: Bool, now: TimeOfDay? = nil) {
        self.today = today
        self.todayMetres = todayMetres
        self.calendar = calendar
        self.settings = settings
        self.alreadyScheduledToday = alreadyScheduledToday
        self.openedRecapToday = openedRecapToday
        self.now = now
    }
}

public enum NotificationDecision: Hashable, Sendable {
    case none
    /// At the person's chosen time. `variant` picks one of the lines for this language.
    case schedule(recap: RecapType, time: TimeOfDay, variant: Int)
}

public protocol NotificationDeciding: Sendable {
    func decide(_ context: NotificationContext) -> NotificationDecision
}
