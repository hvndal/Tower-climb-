import FactumCore
import Foundation

public enum CollectionLogic {
    /// The same thing seen again in the same window is the same entry, so it needs the same id.
    public static func entryID(itemID: String, periodStart: DayStamp, window: PeriodKind) -> UUID {
        let text = "\(itemID)|\(periodStart)|\(window.rawValue)"
        // FNV-1a, twice with different starts, for 128 stable bits.
        func hash(_ start: UInt64) -> UInt64 {
            text.utf8.reduce(start) { ($0 ^ UInt64($1)) &* 0x0000_0100_0000_01B3 }
        }
        let a = hash(0xCBF2_9CE4_8422_2325)
        let b = hash(0x9E37_79B9_7F4A_7C15)
        func byte(_ value: UInt64, _ index: Int) -> UInt8 { UInt8(truncatingIfNeeded: value >> (8 * index)) }
        return UUID(uuid: (
            byte(a, 0), byte(a, 1), byte(a, 2), byte(a, 3), byte(a, 4), byte(a, 5), byte(a, 6), byte(a, 7),
            byte(b, 0), byte(b, 1), byte(b, 2), byte(b, 3), byte(b, 4), byte(b, 5), byte(b, 6), byte(b, 7)
        ))
    }

    /// The entry for one recap card the person has seen, or nil when the card shows no landmark.
    public static func entry(for kind: RecapCardKind, in recap: Recap) -> CollectionEntry? {
        // The share card repeats card 2.
        let card = kind == .share ? nil : recap.card(kind)
        guard let result = card?.payload.comparisonResult else { return nil }
        return entry(for: result, period: recap.period)
    }

    public static func entry(for result: FactumCore.ComparisonResult, period: ActivityPeriod) -> CollectionEntry {
        CollectionEntry(
            id: entryID(itemID: result.comparisonID, periodStart: period.first, window: period.kind),
            itemID: result.comparisonID, day: period.first, window: period.kind,
            metres: result.covered.least.metres)
    }

    /// The last day the entry's window covers, which decides whether the free plan still shows it.
    public static func lastDay(of entry: CollectionEntry) -> DayStamp {
        switch entry.window {
        case .day, .run: entry.day
        case .week: entry.day.adding(days: 6)
        case .month: ActivityPeriod.month(containing: entry.day).last
        case .year: ActivityPeriod.year(containing: entry.day).last
        }
    }
}
