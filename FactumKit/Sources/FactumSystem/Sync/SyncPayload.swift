import FactumCore
import Foundation

/// What the iPhone tells the Watch, so both show the same day: the choices that matter there,
/// today's recap, and when all data was last deleted. No routes and no history.
public struct SyncPayload: Hashable, Sendable, Codable {
    public var installSeed: UInt64
    public var units: UnitsPreference
    public var wheelchairOverride: Bool?
    public var recapsPaused: Bool
    public var excludedKinds: Set<String>
    public var name: String?
    public var nameAsked: Bool
    public var todayRecap: Recap?
    /// When "Delete All Data" was last used on the iPhone. The Watch then deletes its own.
    public var resetAt: Date?

    public init(settings: UserSettings, todayRecap: Recap?, resetAt: Date? = nil) {
        installSeed = settings.installSeed
        units = settings.units
        wheelchairOverride = settings.wheelchairOverride
        recapsPaused = settings.recapsPaused
        excludedKinds = settings.excludedKinds
        name = settings.name
        nameAsked = settings.nameAsked
        self.todayRecap = todayRecap
        self.resetAt = resetAt
    }

    /// Whether this asks for a delete that the Watch, which last did one at `last`, has not done.
    public func asksForReset(after last: Date?) -> Bool {
        guard let resetAt else { return false }
        return last.map { resetAt > $0 } ?? true
    }

    /// The Watch's settings with the iPhone's choices applied. The rest stays its own.
    public func merged(into settings: UserSettings) -> UserSettings {
        var result = settings
        result.installSeed = installSeed
        result.units = units
        result.wheelchairOverride = wheelchairOverride
        result.recapsPaused = recapsPaused
        result.excludedKinds = excludedKinds
        result.name = name
        result.nameAsked = nameAsked
        return result
    }
}
