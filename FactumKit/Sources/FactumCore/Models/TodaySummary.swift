import Foundation

/// The small value the app writes to the app group for widgets, complications and intents.
public struct TodaySummary: Hashable, Sendable, Codable {
    public var day: DayStamp
    public var metres: Double
    public var steps: Int
    public var flights: Int
    /// Id of today's comparison or feat, once matched.
    public var itemID: String?
    public var verdict: Verdict
    public var photoID: String?
    public var isExample: Bool
    public var isPro: Bool
    public var updatedAt: Date
    /// The units choice, so widgets and Siri format distances as the app does. Nil means automatic.
    public var units: UnitsPreference?
    /// Lock Screen widgets hide numbers. Nil means yes.
    public var hidesNumbersOnLockScreen: Bool?

    public init(day: DayStamp, metres: Double = 0, steps: Int = 0, flights: Int = 0, itemID: String? = nil, verdict: Verdict = .none, photoID: String? = nil, isExample: Bool = false, isPro: Bool = false, updatedAt: Date, units: UnitsPreference? = nil, hidesNumbersOnLockScreen: Bool? = nil) {
        self.day = day
        self.metres = metres
        self.steps = steps
        self.flights = flights
        self.itemID = itemID
        self.verdict = verdict
        self.photoID = photoID
        self.isExample = isExample
        self.isPro = isPro
        self.updatedAt = updatedAt
        self.units = units
        self.hidesNumbersOnLockScreen = hidesNumbersOnLockScreen
    }
}
