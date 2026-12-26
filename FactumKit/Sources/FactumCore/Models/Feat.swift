import Foundation

public enum FeatUnit: String, Hashable, Sendable, Codable {
    case metres, flights
}

public struct FocalPoint: Hashable, Sendable, Codable {
    /// 0...1 from the left and from the top.
    public var x: Double
    public var y: Double

    public init(x: Double = 0.5, y: Double = 0.5) {
        self.x = x
        self.y = y
    }
}

/// A feat for the live run chain, the Collection and the year matching.
/// Text lives in the string catalog under `FeatKeys`.
public struct Feat: Identifiable, Hashable, Sendable, Codable {
    public var id: String
    public var metric: ComparisonMetric
    /// In `unit`.
    public var value: Double
    public var unit: FeatUnit
    public var windows: [PeriodKind]
    /// Free text grouping used by the "which kinds to include" setting and the Collection filter.
    public var kind: String
    public var truth: TruthLabel
    public var source: String
    public var regions: [String]
    public var photoID: String?
    public var focalPoint: FocalPoint

    public init(
        id: String, metric: ComparisonMetric = .distance, value: Double, unit: FeatUnit = .metres,
        windows: [PeriodKind] = [.day, .run], kind: String = "", truth: TruthLabel = .recorded,
        source: String = "", regions: [String] = [], photoID: String? = nil, focalPoint: FocalPoint = FocalPoint()
    ) {
        self.id = id
        self.metric = metric
        self.value = value
        self.unit = unit
        self.windows = windows
        self.kind = kind
        self.truth = truth
        self.source = source
        self.regions = regions
        self.photoID = photoID
        self.focalPoint = focalPoint
    }

    /// The distance at which a run hits this feat. Nil for feats counted in flights.
    public var metres: Double? { unit == .metres ? value : nil }
}

public enum FeatKeys {
    public static func name(_ featID: String) -> String { "feat.\(featID).name" }
    public static func headline(_ featID: String) -> String { "feat.\(featID).headline" }
    public static func story(_ featID: String) -> String { "feat.\(featID).story" }
}

/// One thing in the Collection.
public struct CollectionEntry: Identifiable, Hashable, Sendable, Codable {
    public var id: UUID
    /// A feat id or a comparison id.
    public var itemID: String
    public var day: DayStamp
    public var window: PeriodKind
    public var metres: Double

    public init(id: UUID = UUID(), itemID: String, day: DayStamp, window: PeriodKind, metres: Double) {
        self.id = id
        self.itemID = itemID
        self.day = day
        self.window = window
        self.metres = metres
    }
}
