import FactumCore
import Foundation

/// The catalogue shipped in this module's resources. `scripts/build_content.py` writes it.
public struct BundledCatalog: ContentCatalog {
    public let version: Int
    public let comparisons: [Comparison]
    public let feats: [Feat]

    private struct Version: Decodable {
        var version: Int
    }

    /// `language` is the app's running localization, such as "ja" or "en-GB".
    ///
    /// In a language that has its own comparison lines, only rows translated into it are returned, so
    /// nobody gets an English sentence in the middle of their own language. English, and a language
    /// that is not shipped (which shows English everywhere), get every row.
    public static func load(language: String? = Bundle.main.preferredLocalizations.first) throws -> BundledCatalog {
        var comparisons = try BundledContent.decode([Comparison].self, from: "comparisons")
        if let language, let translated = try lineLanguages()[language] {
            let ids = Set(translated)
            comparisons = comparisons.filter { ids.contains($0.id) }
        }
        return BundledCatalog(
            version: try BundledContent.decode(Version.self, from: "content-version").version,
            comparisons: comparisons,
            feats: try BundledContent.decode([Feat].self, from: "feats")
        )
    }

    /// Languages other than English that have their own lines, with the comparison ids translated.
    public static func lineLanguages() throws -> [String: [String]] {
        try BundledContent.decode([String: [String]].self, from: "line-languages")
    }
}

enum BundledContent {
    static func decode<T: Decodable>(_ type: T.Type, from name: String) throws -> T {
        guard let url = Bundle.module.url(forResource: name, withExtension: "json") else {
            throw CocoaError(.fileNoSuchFile)
        }
        return try JSONDecoder().decode(T.self, from: Data(contentsOf: url))
    }
}
