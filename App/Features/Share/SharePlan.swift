// Which cards may be shared and what each picture is about. Pure.

import FactumCore
import Foundation

/// What a share picture shows, taken only from the stored recap.
enum ShareFacts: Equatable, Sendable {
    /// "I moved 5.2 km today."
    case number
    /// One comparison: card 2, the climb, or the odd one.
    case comparison(ComparisonResult)
    case bestDay(days: [DayStamp], metres: Double)
    /// The weekly poster: a headline and three small totals.
    case poster(ComparisonResult?)

    var result: ComparisonResult? {
        switch self {
        case .comparison(let result): result
        case .poster(let result): result
        case .number, .bestDay: nil
        }
    }
}

/// How the period is spoken of on the picture, so a bare "5.2 km" is never shown.
enum SharePeriod: Equatable, Sendable {
    case today, todaySoFar, thisWeek, thisMonth
    /// Over: the picture then carries the date.
    case past
}

enum SharePlan {
    /// Nil for cards that are never shared: the busiest hour and "your type" reveal a routine.
    static func facts(of recap: Recap, cardIndex: Int) -> ShareFacts? {
        guard recap.cards.indices.contains(cardIndex) else { return nil }
        let card = recap.cards[cardIndex]
        guard card.kind.isShareable else { return nil }
        switch (card.kind, card.payload) {
        case (.share, .share(let result)):
            if recap.type == .week { return .poster(result) }
            return result.map(ShareFacts.comparison) ?? .number
        case (_, .number):
            return .number
        case (_, .comparison(let result)):
            return .comparison(result)
        case (_, .bestDay(let days, let metres, _)):
            return days.isEmpty ? nil : .bestDay(days: days, metres: metres)
        default:
            return nil
        }
    }

    /// The small button next to close. The last card has its glass bar instead.
    static func hasCardButton(_ recap: Recap, cardIndex: Int) -> Bool {
        facts(of: recap, cardIndex: cardIndex) != nil && recap.cards[cardIndex].kind != .share
    }

    /// The card the glass bar shares: the last card, else the main comparison, else the number.
    static func mainCardIndex(_ recap: Recap) -> Int? {
        for kind in [RecapCardKind.share, .forComparison, .yourNumber, .yourWeek] {
            if let index = recap.cards.firstIndex(where: { $0.kind == kind }), facts(of: recap, cardIndex: index) != nil {
                return index
            }
        }
        return nil
    }

    /// Every shareable card in order. A closing card that would be the very same picture as an
    /// earlier one is left out (the weekly poster is its own picture).
    static func shareAllIndices(_ recap: Recap) -> [Int] {
        var seen: [ShareFacts] = []
        return recap.cards.indices.filter { index in
            guard let facts = facts(of: recap, cardIndex: index), !seen.contains(facts) else { return false }
            seen.append(facts)
            return true
        }
    }

    static func period(of recap: Recap, today: DayStamp) -> SharePeriod {
        guard recap.period.contains(today) else { return .past }
        switch recap.type {
        case .day: return recap.isFinal ? .today : .todaySoFar
        case .week: return .thisWeek
        case .month: return .thisMonth
        }
    }

    /// Laps or crossings to draw, never contradicting the sentence: an "almost" never closes the
    /// last lap, and a reached count never falls short of it.
    static func laps(_ result: ComparisonResult) -> Double {
        guard result.size.millimetres > 0 else { return 0 }
        let laps = Double(result.covered.least.millimetres) / Double(result.size.millimetres)
        let count = Double(result.verdict.count)
        switch result.verdict.kind {
        case .almost: return min(max(laps, count - 1), count - 0.05)
        case .times, .about: return max(laps, count)
        case .moreThan: return max(laps, count + 0.05)
        case .none: return laps
        }
    }
}
