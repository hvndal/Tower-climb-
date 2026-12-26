import Foundation

/// Distance and steps in one hour of the day (0 to 23), summed over the snapshot's period.
public struct HourBucket: Hashable, Sendable, Codable {
    public var hour: Int
    public var metres: Double
    public var steps: Int

    public init(hour: Int, metres: Double, steps: Int = 0) {
        self.hour = hour
        self.metres = metres
        self.steps = steps
    }
}

public struct DayTotals: Hashable, Sendable, Codable {
    public var day: DayStamp
    public var walkingRunningMetres: Double
    public var wheelchairMetres: Double
    public var steps: Int
    public var flightsClimbed: Int

    public init(day: DayStamp, walkingRunningMetres: Double = 0, wheelchairMetres: Double = 0, steps: Int = 0, flightsClimbed: Int = 0) {
        self.day = day
        self.walkingRunningMetres = walkingRunningMetres
        self.wheelchairMetres = wheelchairMetres
        self.steps = steps
        self.flightsClimbed = flightsClimbed
    }
}

/// Everything read from Health for one period. All engine work starts from this value.
public struct ActivitySnapshot: Hashable, Sendable, Codable {
    public var period: ActivityPeriod
    public var usesWheelchair: Bool
    public var walkingRunningMetres: Double
    public var wheelchairMetres: Double
    public var wheelchairPushes: Int
    public var steps: Int
    public var flightsClimbed: Int
    public var cyclingMetres: Double
    public var swimmingMetres: Double
    public var hours: [HourBucket]
    public var days: [DayTotals]
    /// The time zone changed inside the period, so hour based cards are hidden.
    public var timeZoneChanged: Bool

    public init(
        period: ActivityPeriod, usesWheelchair: Bool = false, walkingRunningMetres: Double = 0,
        wheelchairMetres: Double = 0, wheelchairPushes: Int = 0, steps: Int = 0, flightsClimbed: Int = 0,
        cyclingMetres: Double = 0, swimmingMetres: Double = 0, hours: [HourBucket] = [],
        days: [DayTotals] = [], timeZoneChanged: Bool = false
    ) {
        self.period = period
        self.usesWheelchair = usesWheelchair
        self.walkingRunningMetres = walkingRunningMetres
        self.wheelchairMetres = wheelchairMetres
        self.wheelchairPushes = wheelchairPushes
        self.steps = steps
        self.flightsClimbed = flightsClimbed
        self.cyclingMetres = cyclingMetres
        self.swimmingMetres = swimmingMetres
        self.hours = hours
        self.days = days
        self.timeZoneChanged = timeZoneChanged
    }

    /// The distance the headline is about: wheelchair distance for wheelchair users, else on foot.
    public var headlineMetres: Double { usesWheelchair ? wheelchairMetres : walkingRunningMetres }

    public var hasData: Bool {
        headlineMetres > 0 || steps > 0 || flightsClimbed > 0 || cyclingMetres > 0 || swimmingMetres > 0 || wheelchairPushes > 0
    }
}
