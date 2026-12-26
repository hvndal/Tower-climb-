import Foundation

// Implemented inside FactumCore by the engine agent. Signatures are the contract for the UI.

/// Section 2 of the recap brief: the true verdict for one comparison.
public protocol ComparisonEvaluating: Sendable {
    func verdict(for comparison: Comparison, covered: LengthRange) -> Verdict
}

/// Which comparison card is being filled.
public enum ComparisonSlot: String, Hashable, Sendable, Codable {
    case comparison, twist, climb, oddOne
}

public struct DealRequest: Hashable, Sendable {
    public var slot: ComparisonSlot
    public var recapType: RecapType
    public var metric: ComparisonMetric
    public var covered: LengthRange
    public var day: DayStamp
    /// Day number, week number or month number.
    public var periodNumber: Int
    public var installSeed: UInt64
    /// The person's own region code, if known.
    public var region: String?
    public var usesWheelchair: Bool
    /// Headline distance of the period, used for the "under 500 m a day" exclusions.
    public var dailyMetres: Double
    /// The card 2 result already drawn for this recap, for the twist, climb and odd one slots.
    public var mainCard: ComparisonResult?

    public init(
        slot: ComparisonSlot, recapType: RecapType, metric: ComparisonMetric, covered: LengthRange, day: DayStamp,
        periodNumber: Int, installSeed: UInt64, region: String? = nil, usesWheelchair: Bool = false,
        dailyMetres: Double = 0, mainCard: ComparisonResult? = nil
    ) {
        self.slot = slot
        self.recapType = recapType
        self.metric = metric
        self.covered = covered
        self.day = day
        self.periodNumber = periodNumber
        self.installSeed = installSeed
        self.region = region
        self.usesWheelchair = usesWheelchair
        self.dailyMetres = dailyMetres
        self.mainCard = mainCard
    }
}

/// The surprise deck. Deterministic: the same request and history give the same answer.
public protocol ComparisonDealing: Sendable {
    func deal(_ request: DealRequest, from comparisons: [Comparison], history: inout DeckHistory) -> ComparisonResult?
}

public struct RecapRequest: Sendable {
    public var type: RecapType
    public var snapshot: ActivitySnapshot
    public var calendar: CalendarContext
    public var installSeed: UInt64
    public var region: String?
    /// The stored provisional recap, so card 2 is kept once opened.
    public var existing: Recap?
    /// The period is over, so the result is stored as final.
    public var isFinal: Bool
    public var now: Date
    /// The person has said yes to "Is 160 km right?". Without it an impossible day gets no comparison.
    public var confirmedBigNumber: Bool

    public init(type: RecapType, snapshot: ActivitySnapshot, calendar: CalendarContext, installSeed: UInt64, region: String? = nil, existing: Recap? = nil, isFinal: Bool = false, now: Date, confirmedBigNumber: Bool = false) {
        self.type = type
        self.snapshot = snapshot
        self.calendar = calendar
        self.installSeed = installSeed
        self.region = region
        self.existing = existing
        self.isFinal = isFinal
        self.now = now
        self.confirmedBigNumber = confirmedBigNumber
    }
}

public protocol RecapAssembling: Sendable {
    /// Nil when there is nothing to recap (no data, or under 100 m).
    func recap(_ request: RecapRequest, catalog: any ContentCatalog, history: inout DeckHistory) -> Recap?
}

/// Year and Collection matching of feats.
public protocol FeatMatching: Sendable {
    func match(_ snapshot: ActivitySnapshot, feats: [Feat], collection: [CollectionEntry], today: DayStamp, region: String?) -> Feat?
}
