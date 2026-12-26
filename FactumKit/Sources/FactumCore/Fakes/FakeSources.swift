import Foundation

/// Health data made from `ExampleData`, or from snapshots a test supplies.
public actor FakeHealthDataSource: HealthDataSource {
    public nonisolated let isAvailable = true
    private var requestNeeded: Bool
    private var overrides: [PeriodKind: ActivitySnapshot] = [:]
    private var continuations: [AsyncStream<Void>.Continuation] = []

    public init(requestNeeded: Bool = false) {
        self.requestNeeded = requestNeeded
    }

    /// Replaces the data for one period kind and notifies observers.
    public func set(_ snapshot: ActivitySnapshot) {
        overrides[snapshot.period.kind] = snapshot
        for continuation in continuations { continuation.yield() }
    }

    public func authorizationRequestNeeded() -> Bool { requestNeeded }
    public func requestAuthorization() { requestNeeded = false }

    public func snapshot(for period: ActivityPeriod, calendar: CalendarContext) -> ActivitySnapshot {
        if let snapshot = overrides[period.kind] { return snapshot }
        switch period.kind {
        case .day, .run:
            return ExampleData.daySnapshot(on: period.first)
        case .week:
            return ExampleData.weekSnapshot(containing: period.first, calendar: calendar)
        case .month, .year:
            var snapshot = ExampleData.weekSnapshot(containing: period.first, calendar: calendar)
            let weeks = Double(period.dayCount) / 7
            snapshot.period = period
            snapshot.walkingRunningMetres *= weeks
            snapshot.steps = Int(Double(snapshot.steps) * weeks)
            snapshot.flightsClimbed = Int(Double(snapshot.flightsClimbed) * weeks)
            snapshot.days = []
            return snapshot
        }
    }

    public func bestRecentDay(endingOn end: DayStamp, days: Int, calendar: CalendarContext) -> ActivitySnapshot? {
        ExampleData.daySnapshot(on: end)
    }

    public func changes() -> AsyncStream<Void> {
        let (stream, continuation) = AsyncStream<Void>.makeStream()
        continuations.append(continuation)
        return stream
    }
}

/// Health is not there: everything is empty. Also the stand in until a real adapter is wired up.
public struct UnavailableHealthDataSource: HealthDataSource {
    public init() {}
    public var isAvailable: Bool { false }
    public func authorizationRequestNeeded() async -> Bool { false }
    public func requestAuthorization() async throws {}
    public func snapshot(for period: ActivityPeriod, calendar: CalendarContext) async throws -> ActivitySnapshot {
        ActivitySnapshot(period: period)
    }
    public func bestRecentDay(endingOn end: DayStamp, days: Int, calendar: CalendarContext) async throws -> ActivitySnapshot? { nil }
    public func changes() async -> AsyncStream<Void> { AsyncStream { $0.finish() } }
}

/// A steady loop at 6:00 per kilometre, one sample per second.
public enum SimulatedRoute {
    public static let metres: Double = 5360
    public static let metresPerSecond: Double = 1000.0 / 360.0

    public static func samples(start: Date, metres: Double = SimulatedRoute.metres) -> [LocationSample] {
        let latitude = 48.8462
        let longitude = 2.3371
        // Four laps of a circle.
        let radius = metres / 4 / (2 * Double.pi)
        let metresPerDegree = 6_371_008.8 * Double.pi / 180
        let count = Int((metres / metresPerSecond).rounded(.up))
        return (0...count).map { second in
            let travelled = min(Double(second) * metresPerSecond, metres)
            let angle = travelled / radius
            return LocationSample(
                latitude: latitude + radius * sin(angle) / metresPerDegree,
                longitude: longitude + radius * cos(angle) / (metresPerDegree * cos(latitude * Double.pi / 180)),
                horizontalAccuracy: 5,
                timestamp: start.addingTimeInterval(Double(second)),
                speed: metresPerSecond,
                altitude: 35
            )
        }
    }
}

/// Plays `SimulatedRoute`, or any samples. Sample timestamps advance one second per sample even
/// when `timeScale` makes them arrive faster, so run logic must use sample time, not the wall clock.
public actor SimulatedLocationSource: LocationSource {
    private var status: LocationAuthorization
    private let samples: [LocationSample]?
    private let timeScale: Double
    private var task: Task<Void, Never>?
    private var continuation: AsyncStream<LocationSample>.Continuation?

    public init(timeScale: Double = 1, samples: [LocationSample]? = nil, authorization: LocationAuthorization = .whenInUse) {
        self.timeScale = max(timeScale, 0.001)
        self.samples = samples
        self.status = authorization
    }

    public func authorization() -> LocationAuthorization { status }

    public func requestWhenInUseAuthorization() -> LocationAuthorization {
        if status == .notDetermined { status = .whenInUse }
        return status
    }

    public var isActive: Bool { continuation != nil }

    public func updates() -> AsyncStream<LocationSample> {
        stop()
        let (stream, continuation) = AsyncStream<LocationSample>.makeStream()
        guard status.allowsUpdates else {
            continuation.finish()
            return stream
        }
        self.continuation = continuation
        let route = samples ?? SimulatedRoute.samples(start: Date())
        let pause = Duration.seconds(1 / timeScale)
        task = Task {
            for sample in route {
                if Task.isCancelled { return }
                continuation.yield(sample)
                try? await Task.sleep(for: pause)
            }
        }
        return stream
    }

    public func stop() {
        task?.cancel()
        task = nil
        continuation?.finish()
        continuation = nil
    }
}

public struct FakeEntitlementSource: EntitlementSource {
    public var value: Entitlement
    public init(_ value: Entitlement = .free) { self.value = value }
    public func current() async -> Entitlement { value }
    public func changes() async -> AsyncStream<Entitlement> {
        AsyncStream { continuation in
            continuation.yield(value)
            continuation.finish()
        }
    }
}
