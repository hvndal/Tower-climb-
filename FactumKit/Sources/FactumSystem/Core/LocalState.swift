import FactumCore
import FactumRun
import Foundation

/// The time zone the app saw on one day.
public struct TimeZoneObservation: Hashable, Sendable, Codable {
    public var day: DayStamp
    public var identifier: String

    public init(day: DayStamp, identifier: String) {
        self.day = day
        self.identifier = identifier
    }
}

/// Small bookkeeping that is not the person's data: what was already shown or scheduled, and the
/// run in progress so it survives a crash.
public struct LocalState: Hashable, Sendable, Codable {
    /// The day a recap notification was scheduled for.
    public var notificationDay: DayStamp?
    /// The day the person last opened a recap.
    public var openedRecapDay: DayStamp?
    /// Which reveal has already played. See `revealKey`.
    public var revealedKey: String?
    /// Recaps whose impossible distance the person confirmed, by recap id.
    public var confirmedRecapIDs: Set<String>
    /// Oldest first. Only changes are kept.
    public var timeZones: [TimeZoneObservation]
    public var activeRun: RunState?
    /// Wins and rating requests. Optional so that state saved before it existed still loads.
    public var review: ReviewHistory?
    /// The day a tapped recap notification was about, until the recap is opened.
    public var tappedNoticeDay: DayStamp?
    /// When "Delete All Data" was last used: on the iPhone, or on the Watch once it heard of it.
    public var resetAt: Date?

    public init(
        notificationDay: DayStamp? = nil, openedRecapDay: DayStamp? = nil, revealedKey: String? = nil,
        confirmedRecapIDs: Set<String> = [], timeZones: [TimeZoneObservation] = [], activeRun: RunState? = nil,
        review: ReviewHistory? = nil, tappedNoticeDay: DayStamp? = nil, resetAt: Date? = nil
    ) {
        self.notificationDay = notificationDay
        self.openedRecapDay = openedRecapDay
        self.revealedKey = revealedKey
        self.confirmedRecapIDs = confirmedRecapIDs
        self.timeZones = timeZones
        self.activeRun = activeRun
        self.review = review
        self.tappedNoticeDay = tappedNoticeDay
        self.resetAt = resetAt
    }

    /// What is left after "Delete All Data" at `date`. What was already asked stays, so that nobody
    /// is asked again for starting over.
    public func reset(at date: Date) -> LocalState {
        LocalState(review: review, resetAt: date)
    }

    /// Remembers the time zone in use today. Keeps about a year.
    public mutating func observe(timeZone identifier: String, on day: DayStamp) {
        if timeZones.last?.identifier == identifier { return }
        timeZones.append(TimeZoneObservation(day: day, identifier: identifier))
        if timeZones.count > 100 { timeZones.removeFirst(timeZones.count - 100) }
    }

    /// Whether the person was seen in more than one time zone during `period`. Hour based cards are
    /// then hidden. Travel that happened while the app was never opened cannot be seen.
    public func timeZoneChanged(in period: ActivityPeriod) -> Bool {
        var seen: Set<String> = []
        // The zone in force when the period began.
        if let before = timeZones.last(where: { $0.day < period.first }) { seen.insert(before.identifier) }
        for observation in timeZones where period.contains(observation.day) { seen.insert(observation.identifier) }
        return seen.count > 1
    }
}

/// Where `LocalState` is kept.
public protocol LocalStateStoring: Sendable {
    func load() -> LocalState
    func save(_ state: LocalState)
}

/// `UserDefaults` of the app itself (not the app group: nothing here is for widgets).
public struct DefaultsLocalStateStore: LocalStateStoring {
    private static let key = "factum.localState"
    public let suiteName: String?

    public init(suiteName: String? = nil) {
        self.suiteName = suiteName
    }

    private var defaults: UserDefaults { suiteName.flatMap { UserDefaults(suiteName: $0) } ?? .standard }

    public func load() -> LocalState {
        defaults.data(forKey: Self.key).flatMap { try? JSONDecoder().decode(LocalState.self, from: $0) } ?? LocalState()
    }

    public func save(_ state: LocalState) {
        if let data = try? JSONEncoder().encode(state) { defaults.set(data, forKey: Self.key) }
    }
}

/// For demo mode and tests.
public final class MemoryLocalStateStore: LocalStateStoring, @unchecked Sendable {
    private let lock = NSLock()
    private var state: LocalState

    public init(_ state: LocalState = LocalState()) {
        self.state = state
    }

    public func load() -> LocalState {
        lock.lock()
        defer { lock.unlock() }
        return state
    }

    public func save(_ state: LocalState) {
        lock.lock()
        defer { lock.unlock() }
        self.state = state
    }
}
