import Foundation

public enum UnitsPreference: String, Hashable, Sendable, Codable, CaseIterable {
    /// Follow the system's measurement system.
    case automatic, metric, imperial
}

public struct UserSettings: Hashable, Sendable, Codable {
    public var units: UnitsPreference
    /// Nil means follow Health.
    public var wheelchairOverride: Bool?
    public var notificationsEnabled: Bool
    public var notificationTime: TimeOfDay
    public var recapsPaused: Bool
    public var spokenCountdownEnabled: Bool
    public var hideNumbersOnLockScreen: Bool
    public var excludedKinds: Set<String>
    /// Asked once in the first recap. Stays on the device.
    public var name: String?
    public var nameAsked: Bool
    /// Chosen once per install; drives the surprise deck.
    public var installSeed: UInt64
    public var showMarkOnShares: Bool
    public var onboardingDone: Bool
    public var revealCount: Int

    public init(
        units: UnitsPreference = .automatic, wheelchairOverride: Bool? = nil, notificationsEnabled: Bool = false,
        notificationTime: TimeOfDay = TimeOfDay(hour: 19, minute: 0), recapsPaused: Bool = false,
        spokenCountdownEnabled: Bool = false, hideNumbersOnLockScreen: Bool = true, excludedKinds: Set<String> = [],
        name: String? = nil, nameAsked: Bool = false, installSeed: UInt64 = 0, showMarkOnShares: Bool = true,
        onboardingDone: Bool = false, revealCount: Int = 0
    ) {
        self.units = units
        self.wheelchairOverride = wheelchairOverride
        self.notificationsEnabled = notificationsEnabled
        self.notificationTime = notificationTime
        self.recapsPaused = recapsPaused
        self.spokenCountdownEnabled = spokenCountdownEnabled
        self.hideNumbersOnLockScreen = hideNumbersOnLockScreen
        self.excludedKinds = excludedKinds
        self.name = name
        self.nameAsked = nameAsked
        self.installSeed = installSeed
        self.showMarkOnShares = showMarkOnShares
        self.onboardingDone = onboardingDone
        self.revealCount = revealCount
    }
}
