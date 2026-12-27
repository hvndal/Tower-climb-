import FactumCore

/// A `HealthDataSource` that can wake the app when new samples arrive (HealthKit background
/// delivery). The handler is awaited before HealthKit is told the delivery was handled, so the app
/// stays awake while it works. Call once, at launch.
public protocol BackgroundHealthSource: HealthDataSource {
    func setUpdateHandler(_ handler: @escaping @Sendable () async -> Void) async
    /// Starts listening again if an error stopped it. Does nothing while it is listening.
    func restartUpdates() async
}

/// A `HealthDataSource` whose wheelchair flag can be overridden from Settings.
public protocol WheelchairAwareHealthSource: HealthDataSource {
    /// Nil follows Health.
    func setWheelchairOverride(_ usesWheelchair: Bool?) async
    /// What applies now: the override, else Health.
    func usesWheelchair() async -> Bool
}

/// Demo mode: the example day, week and month, with the wheelchair switch doing something visible.
public actor DemoHealthDataSource: WheelchairAwareHealthSource {
    public nonisolated let isAvailable = true
    private let base = FakeHealthDataSource()
    private var override: Bool?

    public init() {}

    public func setWheelchairOverride(_ usesWheelchair: Bool?) { override = usesWheelchair }
    public func usesWheelchair() -> Bool { override ?? false }
    public func authorizationRequestNeeded() async -> Bool { await base.authorizationRequestNeeded() }
    public func requestAuthorization() async throws { await base.requestAuthorization() }
    public func changes() async -> AsyncStream<Void> { await base.changes() }

    public func snapshot(for period: ActivityPeriod, calendar: CalendarContext) async throws -> ActivitySnapshot {
        chair(await base.snapshot(for: period, calendar: calendar))
    }

    public func bestRecentDay(endingOn end: DayStamp, days: Int, calendar: CalendarContext) async throws -> ActivitySnapshot? {
        await base.bestRecentDay(endingOn: end, days: days, calendar: calendar).map { chair($0) }
    }

    /// The same example, moved onto wheels.
    private func chair(_ snapshot: ActivitySnapshot) -> ActivitySnapshot {
        guard override == true else { return snapshot }
        var result = snapshot
        result.wheelchairMetres = snapshot.walkingRunningMetres
        result.walkingRunningMetres = 0
        result.wheelchairPushes = Int(Double(snapshot.steps) * 0.7)
        result.days = snapshot.days.map { DayTotals(day: $0.day, wheelchairMetres: $0.walkingRunningMetres) }
        return HealthSnapshotBuilder.applying(wheelchair: true, to: result)
    }
}
