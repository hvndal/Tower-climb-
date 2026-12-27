/// The three moments of the reveal: the number (recap card 1), the comparison (card 2), at rest.
enum TodayRevealPhase: Hashable, Sendable {
    case number, comparison, rest

    /// Seconds the number stays before the photo lights up: the dial, and a beat to read it.
    static let numberDuration = 2.6
    /// Seconds for the light to race and stop.
    static let raceDuration = 1.6
    /// Seconds between the stop and the headline.
    static let hold = 0.5
    /// Seconds the headline is lime before Today rests. About 5.5 seconds in all.
    static let landedDuration = 0.8

    /// What a tap, or the clock, goes to next. A day without a comparison goes straight to rest.
    func next(hasComparison: Bool) -> TodayRevealPhase {
        switch self {
        case .number: hasComparison ? .comparison : .rest
        case .comparison, .rest: .rest
        }
    }
}
