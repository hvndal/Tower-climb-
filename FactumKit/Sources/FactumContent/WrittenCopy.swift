import Foundation

/// A row of `brief/data/local-lines.csv`: a sentence already written in the language it is for.
/// Reference wording for translators; the app shows lines from the string catalog.
public struct LocalLine: Codable, Hashable, Sendable {
    public var comparisonID: String
    /// As in the CSV, for example "ja", "fr-CA" or "zh-Hant-HK".
    public var language: String
    /// `{n}` is the count.
    public var exact: String?
    public var almost: String?
    public var multiple: String?
    public var detail: String?

    public static func load() throws -> [LocalLine] {
        try BundledContent.decode([LocalLine].self, from: "local-lines")
    }
}

/// A row of `brief/data/recap-copy.csv`: the example wording of the recap cards in one locale.
public struct RecapCopy: Codable, Hashable, Sendable {
    public var locale: String
    public var address: String
    public var opener: String
    public var forComparison: String
    public var almostTenLaps: String
    public var nineLaps: String
    public var oneLapAndABit: String
    public var fullHeight: String
    public var weeklyTitle: String
    public var shareButton: String
    public var notes: String

    public static func load() throws -> [RecapCopy] {
        try BundledContent.decode([RecapCopy].self, from: "recap-copy")
    }
}
