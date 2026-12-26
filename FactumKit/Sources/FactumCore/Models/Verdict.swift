import Foundation

public enum VerdictKind: String, Hashable, Sendable, Codable, CaseIterable {
    case almost, times, moreThan, about, none

    /// The wording used in the test CSVs: "almost N", "N times", "more than N", "about", "none".
    public init?(testLabel: String) {
        switch testLabel {
        case "almost N": self = .almost
        case "N times": self = .times
        case "more than N": self = .moreThan
        case "about": self = .about
        case "none": self = .none
        default: return nil
        }
    }
}

public struct Verdict: Hashable, Sendable, Codable {
    public var kind: VerdictKind
    /// N. 0 when `kind == .none`.
    public var count: Int

    public init(kind: VerdictKind, count: Int) {
        self.kind = kind
        self.count = kind == .none ? 0 : count
    }

    public static let none = Verdict(kind: .none, count: 0)
    public var isTrue: Bool { kind != .none }

    /// The sentence column this verdict uses.
    public var lineForm: LineForm? {
        switch (kind, count > 1) {
        case (.almost, false): .almost
        case (.almost, true): .almostMultiple
        case (.times, false): .exact
        case (.times, true): .multiple
        case (.moreThan, false): .more
        case (.moreThan, true): .moreMultiple
        case (.about, _): .about
        case (.none, _): nil
        }
    }
}

/// The seven sentence columns of `comparisons.csv`.
public enum LineForm: String, Hashable, Sendable, Codable, CaseIterable, CodingKeyRepresentable {
    case exact, almost, multiple, about, more
    case almostMultiple = "almost_multiple"
    case moreMultiple = "more_multiple"

    public var csvColumn: String { "line_" + rawValue }
}

/// "You ..." on the person's own screen, "I ..." on share cards.
public enum LineVoice: String, Hashable, Sendable, Codable, CaseIterable {
    case you, me
}

/// Semantic keys for comparison text in the string catalog. The content step writes entries with
/// exactly these keys into `Localization/en/`.
///
/// A sentence with a count (`Verdict.count > 1`) takes two arguments: the count as `Int`
/// (argument 1, picks the grammatical form, `"selectorOnly": true`) and the already formatted
/// count phrase as `String` (argument 2, `%2$@`, for example "twice" or "ten times").
public enum ComparisonKeys {
    public static func line(_ comparisonID: String, _ form: LineForm, _ voice: LineVoice) -> String {
        "cmp.\(comparisonID).\(form.rawValue).\(voice.rawValue)"
    }

    public static func detail(_ comparisonID: String) -> String { "cmp.\(comparisonID).detail" }
}

/// What gets stored with a recap: the verdict plus the sizes and source it was judged against,
/// so a stored recap never changes when content is updated.
public struct ComparisonResult: Hashable, Sendable, Codable {
    public var comparisonID: String
    public var verdict: Verdict
    public var covered: LengthRange
    public var size: Length
    public var minimumSize: Length
    public var maximumSize: Length
    public var sizeSource: String
    public var truth: TruthLabel

    public init(comparison: Comparison, verdict: Verdict, covered: LengthRange) {
        self.comparisonID = comparison.id
        self.verdict = verdict
        self.covered = covered
        self.size = comparison.value
        self.minimumSize = comparison.minimum
        self.maximumSize = comparison.maximum
        self.sizeSource = comparison.source
        self.truth = comparison.truth
    }
}
