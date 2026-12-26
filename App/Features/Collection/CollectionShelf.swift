import FactumCore
import Foundation

/// Turns stored Collection entries into what the screen shows. Pure, so it can be tested alone.
/// Only things the person has had are ever listed: nothing locked, nothing still to come.
enum CollectionShelf {
    /// The words on a photo frame.
    enum Words: Hashable {
        /// A comparison: the sentence the person was told, or one worked out from the stored metres.
        case sentence(FactumCore.ComparisonResult)
        /// A feat: its name in the string catalog.
        case featName(String)
    }

    struct Item: Identifiable, Hashable {
        var entry: CollectionEntry
        var words: Words
        /// A `Feat.kind`, or a comparison's deck.
        var kind: String
        var truth: TruthLabel
        var source: String
        var photoID: String?
        var id: UUID { entry.id }
    }

    /// The order of the filter menu.
    static let kindOrder = [
        "places", "history", "myth", "race", "sport", "creatures", "nature", "space",
        "job", "transport", "food", "science", "deep", "odd",
    ]

    /// Newest first. Entries whose landmark is not in this language's catalogue are left out.
    static func items(_ entries: [CollectionEntry], recaps: [Recap], catalog: any ContentCatalog) -> [Item] {
        let comparisons = Dictionary(catalog.comparisons.map { ($0.id, $0) }, uniquingKeysWith: { first, _ in first })
        let feats = Dictionary(catalog.feats.map { ($0.id, $0) }, uniquingKeysWith: { first, _ in first })
        return entries
            .sorted { ($0.day.dayNumber, $1.itemID) > ($1.day.dayNumber, $0.itemID) }
            .compactMap { item($0, recaps: recaps, comparison: comparisons[$0.itemID], feat: feats[$0.itemID]) }
    }

    private static func item(_ entry: CollectionEntry, recaps: [Recap], comparison: Comparison?, feat: Feat?) -> Item? {
        // A run passes feats. A recap deals comparisons.
        if entry.window == .run, let feat { return featItem(entry, feat) }
        if let comparison,
            let result = stored(for: entry, in: recaps) ?? judged(entry, against: comparison) {
            return Item(
                entry: entry, words: .sentence(result), kind: feat?.kind ?? comparison.deck.rawValue,
                truth: result.truth, source: result.sizeSource, photoID: comparison.photoID ?? feat?.photoID)
        }
        return feat.map { featItem(entry, $0) }
    }

    private static func featItem(_ entry: CollectionEntry, _ feat: Feat) -> Item {
        Item(
            entry: entry, words: .featName(feat.id), kind: feat.kind, truth: feat.truth, source: feat.source,
            photoID: feat.photoID)
    }

    /// The result exactly as the recap stored it, so an old sentence never changes.
    static func stored(for entry: CollectionEntry, in recaps: [Recap]) -> FactumCore.ComparisonResult? {
        for recap in recaps where recap.period.kind == entry.window && recap.period.first == entry.day {
            let results = recap.cards.compactMap(\.payload.comparisonResult) + (recap.activityComparisons ?? [])
            if let result = results.first(where: { $0.comparisonID == entry.itemID }) { return result }
        }
        return nil
    }

    /// For an entry whose recap is gone. Nil when the stored metres support no true sentence.
    static func judged(_ entry: CollectionEntry, against comparison: Comparison) -> FactumCore.ComparisonResult? {
        let least = Length(personMetres: entry.metres)
        // A climb is a range: a flight is 3.0 to 3.048 m, and the entry keeps the low end.
        let most = comparison.metric == .climb
            ? Length(personMetres: entry.metres * Double(LengthRange.flightMaximumMillimetres) / Double(LengthRange.flightMinimumMillimetres))
            : least
        let covered = LengthRange(least: least, most: most)
        let verdict = ComparisonEvaluator().verdict(for: comparison, covered: covered)
        guard verdict.isTrue else { return nil }
        return FactumCore.ComparisonResult(comparison: comparison, verdict: verdict, covered: covered)
    }

    /// Only kinds the person actually has, so the filter never lists an empty one.
    static func kinds(in items: [Item]) -> [String] {
        let present = Set(items.map(\.kind))
        return kindOrder.filter(present.contains) + present.subtracting(kindOrder).filter { !$0.isEmpty }.sorted()
    }

    static func filtered(_ items: [Item], kind: String?) -> [Item] {
        guard let kind else { return items }
        return items.filter { $0.kind == kind }
    }

    /// The string key naming a kind. Feat kinds share the content's keys.
    static func kindKey(_ kind: String) -> String {
        switch kind {
        case "transport", "food", "science", "deep", "odd": "collection.kind.\(kind)"
        default: "feat.kind.\(kind)"
        }
    }
}
