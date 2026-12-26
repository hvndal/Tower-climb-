import FactumCore
import Foundation

/// The sums a Health source reads, before they become an `ActivitySnapshot`. Every value comes from
/// a statistics query, which merges the iPhone and the Watch, so nothing is counted twice.
public struct HealthReadings: Hashable, Sendable {
    public var walkingRunningMetres: [DayStamp: Double] = [:]
    public var wheelchairMetres: [DayStamp: Double] = [:]
    public var steps: [DayStamp: Double] = [:]
    public var flights: [DayStamp: Double] = [:]
    public var pushes: [DayStamp: Double] = [:]
    public var cyclingMetres: [DayStamp: Double] = [:]
    public var swimmingMetres: [DayStamp: Double] = [:]
    /// Keyed by hour of day, 0 to 23, summed over the period. The distance is the headline one:
    /// wheelchair distance for wheelchair users, else walking and running.
    public var hourMetres: [Int: Double] = [:]
    public var hourSteps: [Int: Double] = [:]

    public init() {}
}

public enum HealthSnapshotBuilder {
    /// Days with no data are kept (as zeros) for day, week and month periods, so charts have every
    /// bar. Sums only include days inside the period.
    public static func snapshot(
        period: ActivityPeriod, readings: HealthReadings, usesWheelchair: Bool, timeZoneChanged: Bool = false
    ) -> ActivitySnapshot {
        let days = period.days.map { day in
            DayTotals(
                day: day,
                walkingRunningMetres: readings.walkingRunningMetres[day] ?? 0,
                wheelchairMetres: readings.wheelchairMetres[day] ?? 0,
                steps: usesWheelchair ? 0 : whole(readings.steps[day]),
                flightsClimbed: usesWheelchair ? 0 : whole(readings.flights[day])
            )
        }
        func total(_ values: [DayStamp: Double]) -> Double {
            days.reduce(0) { $0 + (values[$1.day] ?? 0) }
        }
        let hours = Set(readings.hourMetres.keys).union(readings.hourSteps.keys).sorted()
            .map { hour in
                HourBucket(
                    hour: hour, metres: readings.hourMetres[hour] ?? 0,
                    steps: usesWheelchair ? 0 : whole(readings.hourSteps[hour]))
            }
            .filter { $0.metres > 0 || $0.steps > 0 }
        return ActivitySnapshot(
            period: period,
            usesWheelchair: usesWheelchair,
            walkingRunningMetres: total(readings.walkingRunningMetres),
            wheelchairMetres: total(readings.wheelchairMetres),
            wheelchairPushes: usesWheelchair ? whole(total(readings.pushes)) : 0,
            steps: days.reduce(0) { $0 + $1.steps },
            flightsClimbed: days.reduce(0) { $0 + $1.flightsClimbed },
            cyclingMetres: total(readings.cyclingMetres),
            swimmingMetres: total(readings.swimmingMetres),
            hours: hours,
            days: days,
            timeZoneChanged: timeZoneChanged
        )
    }

    /// Counts round down: nobody is told they climbed a flight they did not finish.
    static func whole(_ value: Double?) -> Int {
        guard let value, value.isFinite, value > 0 else { return 0 }
        return Int((value + 1e-6).rounded(.down))
    }

    /// The day with the most headline distance, or nil when none has any.
    public static func bestDay(_ metres: [DayStamp: Double]) -> DayStamp? {
        metres.filter { $0.value > 0 }
            .max { $0.value != $1.value ? $0.value < $1.value : $0.key < $1.key }?.key
    }

    /// Applies the wheelchair choice from Settings to a snapshot read with the other one.
    public static func applying(wheelchair: Bool, to snapshot: ActivitySnapshot) -> ActivitySnapshot {
        guard snapshot.usesWheelchair != wheelchair else { return snapshot }
        var result = snapshot
        result.usesWheelchair = wheelchair
        if wheelchair {
            result.steps = 0
            result.flightsClimbed = 0
            result.days = result.days.map { DayTotals(day: $0.day, walkingRunningMetres: $0.walkingRunningMetres, wheelchairMetres: $0.wheelchairMetres) }
            result.hours = result.hours.map { HourBucket(hour: $0.hour, metres: $0.metres) }
        } else {
            result.wheelchairPushes = 0
        }
        return result
    }
}
