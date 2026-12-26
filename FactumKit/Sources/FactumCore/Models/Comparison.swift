import Foundation

public enum ComparisonMetric: String, Hashable, Sendable, Codable, CaseIterable {
    case distance, climb, swim, cycle
    case wheelchairDistance = "wheelchair distance"
}

public enum Deck: String, Hashable, Sendable, Codable, CaseIterable {
    case places, sport, space, odd, creatures, transport, food, science, deep
}

/// How a comparison row may be used. See section 2 of the recap brief.
public enum ComparisonUse: String, Hashable, Sendable, Codable, CaseIterable {
    case all, multiples, band, reach
    case noMultiples = "no multiples"
}

public enum ComparisonWindow: String, Hashable, Sendable, Codable, CaseIterable {
    case both, week, day

    public func allows(_ recap: RecapType) -> Bool {
        switch recap {
        case .day: self != .week
        case .week: self != .day
        // Month feats use both and week rows.
        case .month: self != .day
        }
    }
}

public enum TruthLabel: String, Hashable, Sendable, Codable, CaseIterable {
    case recorded = "Recorded"
    case disputed = "Disputed"
    case legend = "Legend"
}

/// One row of `brief/data/comparisons.csv`. The JSON in `FactumContent` uses this exact shape.
public struct Comparison: Identifiable, Hashable, Sendable, Codable {
    public var id: String
    public var place: String
    public var subject: String
    public var deck: Deck
    public var core: Bool
    public var metric: ComparisonMetric
    /// The published figure.
    public var value: Length
    /// Smallest and largest defensible figure.
    public var minimum: Length
    public var maximum: Length
    public var truth: TruthLabel
    public var use: ComparisonUse
    /// English source sentences with `{n}` where the count goes. A missing form means that verdict
    /// is not used for this row. On screen text comes from the string catalog, see `ComparisonKeys`.
    public var lines: [LineForm: String]
    public var detail: String
    public var window: ComparisonWindow
    /// Empty means no particular region. Values are ISO region codes.
    public var regions: [String]
    public var vivid: Int
    public var shareOK: Bool
    public var wheelchairOK: Bool
    public var asOf: String?
    public var kind: String
    public var source: String
    public var note: String
    /// File name (without extension) of this row's own photo, if one ships.
    public var photoID: String?
    /// Position in the CSV file, the last sort tie break.
    public var fileOrder: Int

    public init(
        id: String, place: String, subject: String, deck: Deck, core: Bool, metric: ComparisonMetric,
        value: Length, minimum: Length, maximum: Length, truth: TruthLabel = .recorded,
        use: ComparisonUse = .all, lines: [LineForm: String] = [:], detail: String = "",
        window: ComparisonWindow = .both, regions: [String] = [], vivid: Int = 1,
        shareOK: Bool = true, wheelchairOK: Bool = true, asOf: String? = nil, kind: String = "",
        source: String = "", note: String = "", photoID: String? = nil, fileOrder: Int = 0
    ) {
        self.id = id
        self.place = place
        self.subject = subject
        self.deck = deck
        self.core = core
        self.metric = metric
        self.value = value
        self.minimum = minimum
        self.maximum = maximum
        self.truth = truth
        self.use = use
        self.lines = lines
        self.detail = detail
        self.window = window
        self.regions = regions
        self.vivid = vivid
        self.shareOK = shareOK
        self.wheelchairOK = wheelchairOK
        self.asOf = asOf
        self.kind = kind
        self.source = source
        self.note = note
        self.photoID = photoID
        self.fileOrder = fileOrder
    }

    public var hasPhoto: Bool { photoID != nil }
}
