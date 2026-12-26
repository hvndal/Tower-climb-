import Foundation

public enum RecapCardKind: String, Hashable, Sendable, Codable, CaseIterable {
    case yourNumber, yourWeek, forComparison, detail, twist, bestDay, climb, yourType, oddOne, share

    /// Share buttons are on every card except the busiest hour and "your type".
    public var isShareable: Bool { self != .detail && self != .yourType }
}

public enum MoverType: String, Hashable, Sendable, Codable, CaseIterable {
    case lastLight, firstLight, lunchBreak, weekend
}

public struct NumberSummary: Hashable, Sendable, Codable {
    public var metres: Double
    public var steps: Int
    public var flights: Int
    public var wheelchairPushes: Int
    public var usesWheelchair: Bool

    public init(metres: Double, steps: Int, flights: Int, wheelchairPushes: Int = 0, usesWheelchair: Bool = false) {
        self.metres = metres
        self.steps = steps
        self.flights = flights
        self.wheelchairPushes = wheelchairPushes
        self.usesWheelchair = usesWheelchair
    }
}

public enum RecapCardPayload: Hashable, Sendable, Codable {
    case number(NumberSummary)
    case comparison(ComparisonResult)
    case busiestHour(hour: Int, metres: Double, share: Double)
    case bestDay(days: [DayStamp], metres: Double, share: Double)
    case moverType(MoverType)
    case share(ComparisonResult?)

    public var comparisonResult: ComparisonResult? {
        switch self {
        case .comparison(let result): result
        case .share(let result): result
        default: nil
        }
    }
}

public struct RecapCard: Identifiable, Hashable, Sendable, Codable {
    public var kind: RecapCardKind
    public var payload: RecapCardPayload
    /// 0...1, for a card whose payload has no share of its own: "61% of your distance came after 5 pm".
    public var portion: Double?
    public var id: String { kind.rawValue }

    public init(kind: RecapCardKind, payload: RecapCardPayload, portion: Double? = nil) {
        self.kind = kind
        self.payload = payload
        self.portion = portion
    }
}

public struct Recap: Identifiable, Hashable, Sendable, Codable {
    public var type: RecapType
    public var period: ActivityPeriod
    public var cards: [RecapCard]
    public var number: NumberSummary
    /// False while the period is still running ("so far"). A final recap is stored once and never changes.
    public var isFinal: Bool
    public var generatedAt: Date
    public var contentVersion: Int
    /// A ride or a swim with its own comparison, so it is never counted as distance on foot.
    /// The metric of each is that of its comparison row.
    public var activityComparisons: [ComparisonResult]?

    public var id: String { Recap.id(type: type, first: period.first) }

    public static func id(type: RecapType, first: DayStamp) -> String { "\(type.rawValue)-\(first)" }

    public init(type: RecapType, period: ActivityPeriod, cards: [RecapCard], number: NumberSummary, isFinal: Bool, generatedAt: Date, contentVersion: Int, activityComparisons: [ComparisonResult]? = nil) {
        self.type = type
        self.period = period
        self.cards = cards
        self.number = number
        self.isFinal = isFinal
        self.generatedAt = generatedAt
        self.contentVersion = contentVersion
        self.activityComparisons = activityComparisons
    }

    public func card(_ kind: RecapCardKind) -> RecapCard? { cards.first { $0.kind == kind } }
}
