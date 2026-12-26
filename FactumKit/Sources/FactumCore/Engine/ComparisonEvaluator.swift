import Foundation

/// Section 2 of the recap brief: the true verdict for one comparison.
///
/// All arithmetic is in whole millimetres with integers, so landing exactly on a target can never
/// read as "almost". A verdict is only returned when the row has an English source line for it
/// (`Comparison.lines`): an empty column means that verdict is not used for that row.
public struct ComparisonEvaluator: ComparisonEvaluating {
    /// Largest N tried by the normal rules.
    public static let largestSearchedCount = 12
    /// A `multiples` row is only used between these counts.
    public static let multiplesRange: ClosedRange<Int64> = 2...99_999

    public init() {}

    public func verdict(for comparison: Comparison, covered: LengthRange) -> Verdict {
        let least = covered.least.millimetres
        let most = covered.most.millimetres
        let smallest = comparison.minimum.millimetres
        let largest = comparison.maximum.millimetres
        guard least > 0, smallest > 0, largest >= smallest else { return .none }

        func usable(_ kind: VerdictKind, _ count: Int) -> Verdict? {
            let verdict = Verdict(kind: kind, count: count)
            guard let form = verdict.lineForm, comparison.lines[form]?.isEmpty == false else { return nil }
            return verdict
        }

        switch comparison.use {
        case .multiples:
            let count = least / largest
            guard Self.multiplesRange.contains(count) else { return .none }
            return usable(.times, Int(count)) ?? .none

        case .band, .reach:
            if most < smallest, 10 * least >= 9 * smallest {
                return usable(.almost, 1) ?? .none
            }
            let inside = comparison.use == .band
                ? least >= smallest && most <= largest
                : least >= largest && most < 2 * smallest
            return inside ? usable(.times, 1) ?? .none : .none

        case .all, .noMultiples:
            let highest = comparison.use == .noMultiples ? 1 : Self.largestSearchedCount
            for count in 1...highest {
                let n = Int64(count)
                // almost N: most < N x min, least >= 0.9 x N x max, N x max - least <= max / 2
                if most < n * smallest, 10 * least >= 9 * n * largest, 2 * (n * largest - least) <= largest,
                    let verdict = usable(.almost, count) {
                    return verdict
                }
                // N times: least >= N x max, most <= 1.05 x N x min
                if least >= n * largest, 100 * most <= 105 * n * smallest, let verdict = usable(.times, count) {
                    return verdict
                }
                // more than N: least > N x max, most < (N + 0.5) x min
                if least > n * largest, 2 * most < (2 * n + 1) * smallest, let verdict = usable(.moreThan, count) {
                    return verdict
                }
                // about (N = 1): least >= 0.95 x max, most <= 1.05 x min, only rows with a line_about
                if count == 1, 100 * least >= 95 * largest, 100 * most <= 105 * smallest,
                    let verdict = usable(.about, 1) {
                    return verdict
                }
            }
            return .none
        }
    }
}
