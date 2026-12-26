import Foundation

/// Read access to Health. HealthKit does not reveal whether reading was allowed, so "no access"
/// and "no data" look the same: an empty snapshot.
public protocol HealthDataSource: Sendable {
    var isAvailable: Bool { get }
    /// True when the system permission sheet has not been shown yet.
    func authorizationRequestNeeded() async -> Bool
    func requestAuthorization() async throws
    func snapshot(for period: ActivityPeriod, calendar: CalendarContext) async throws -> ActivitySnapshot
    /// The day with the most headline distance in the `days` days ending on `end`, or nil if none has data.
    func bestRecentDay(endingOn end: DayStamp, days: Int, calendar: CalendarContext) async throws -> ActivitySnapshot?
    /// Yields whenever new samples arrive. Finishes if observing is not possible.
    func changes() async -> AsyncStream<Void>
}

public enum LocationAuthorization: String, Hashable, Sendable {
    case notDetermined, denied, restricted, whenInUse, always

    public var allowsUpdates: Bool { self == .whenInUse || self == .always }
}

public struct LocationSample: Hashable, Sendable, Codable {
    public var latitude: Double
    public var longitude: Double
    /// Metres. Negative means invalid, as in Core Location.
    public var horizontalAccuracy: Double
    public var timestamp: Date
    /// Metres per second, if known.
    public var speed: Double?
    public var altitude: Double?
    /// Precise location is switched off.
    public var isReducedAccuracy: Bool

    public init(latitude: Double, longitude: Double, horizontalAccuracy: Double, timestamp: Date, speed: Double? = nil, altitude: Double? = nil, isReducedAccuracy: Bool = false) {
        self.latitude = latitude
        self.longitude = longitude
        self.horizontalAccuracy = horizontalAccuracy
        self.timestamp = timestamp
        self.speed = speed
        self.altitude = altitude
        self.isReducedAccuracy = isReducedAccuracy
    }
}

/// GPS. Location must only be on between `updates()` and `stop()`.
public protocol LocationSource: Sendable {
    func authorization() async -> LocationAuthorization
    /// Asks for When In Use only.
    func requestWhenInUseAuthorization() async -> LocationAuthorization
    /// Starts location. The stream finishes after `stop()`.
    func updates() async -> AsyncStream<LocationSample>
    func stop() async
    var isActive: Bool { get async }
}

public struct StepDistanceSample: Hashable, Sendable {
    /// Total since the start of the run.
    public var metres: Double
    public var timestamp: Date

    public init(metres: Double, timestamp: Date) {
        self.metres = metres
        self.timestamp = timestamp
    }
}

/// Distance estimated from steps, used when there is no GPS.
public protocol StepDistanceSource: Sendable {
    func updates(from start: Date) async -> AsyncStream<StepDistanceSample>
    func stop() async
}

/// The system workout (HKWorkoutSession and HKLiveWorkoutBuilder).
public protocol WorkoutRecording: Sendable {
    func start(_ activity: RunActivity, at date: Date) async throws
    func pause() async
    func resume() async
    func addRoute(_ samples: [LocationSample]) async
    func end(at date: Date) async throws
    func discard() async
    /// The activity of a session that survived a crash, if there is one.
    func recover() async -> RunActivity?
}

public protocol EntitlementSource: Sendable {
    func current() async -> Entitlement
    func changes() async -> AsyncStream<Entitlement>
}
