import FactumCore
import Foundation

/// What a complication may show. It reads only what the Watch app stored.
enum ComplicationState: Equatable {
    /// Complications are part of Factum Pro.
    case locked
    /// Nothing for today yet.
    case waiting
    /// `headline` is nil until the app has dealt today's comparison.
    case day(distance: String, headline: String?, isExample: Bool, hidesNumbers: Bool)

    /// - Parameters:
    ///   - stored: The last summary the app wrote, of any day: it says what the person has paid for.
    ///   - content: The same summary if it is still today's.
    static func make(stored: TodaySummary?, content: TodayContent) -> ComplicationState {
        guard let stored else { return .waiting }
        guard stored.isPro else { return .locked }
        guard let summary = content.summary, let distance = content.distance else { return .waiting }
        return .day(
            distance: distance, headline: content.headline, isExample: summary.isExample,
            hidesNumbers: summary.hidesNumbersOnLockScreen ?? true)
    }

    /// What is true once the day is over, before the app has run again.
    var atMidnight: ComplicationState {
        self == .locked ? .locked : .waiting
    }

    /// How much the Smart Stack should want this: most in the evening, when the day has its sentence.
    func relevance(hour: Int) -> Float {
        guard case .day(_, let headline, let isExample, _) = self, !isExample else { return 0 }
        guard headline != nil else { return 10 }
        return hour >= 17 ? 60 : 30
    }
}
