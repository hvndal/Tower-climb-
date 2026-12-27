// The rules of the story player that need no screen: which pages a recap has, how long each
// stays, what a touch means, which drawing a comparison gets. Pure, so it can be tested anywhere.

import FactumCore
import Foundation

/// One screen of a recap.
struct RecapPage: Identifiable, Equatable, Sendable {
    enum Content: Equatable, Sendable {
        case number(NumberSummary)
        /// Card 2, the twist, the climb and the odd one: `kind` says which.
        case comparison(FactumCore.ComparisonResult)
        /// A ride or a swim, with its own comparison. Not one of the recap's stored cards.
        case activity(FactumCore.ComparisonResult)
        case busiestHour(hour: Int, metres: Double, share: Double)
        case bestDay(days: [DayStamp], metres: Double, share: Double)
        case moverType(MoverType, portion: Double?)
        case share(FactumCore.ComparisonResult?)
    }

    var id: String
    var content: Content
    var kind: RecapCardKind?
    /// Position in `Recap.cards`, which is what the share buttons take. Nil for extra pages.
    var cardIndex: Int?

    var result: FactumCore.ComparisonResult? {
        switch content {
        case .comparison(let result), .activity(let result): result
        case .share(let result): result
        default: nil
        }
    }

    /// The small share button next to close: never on the routine cards, never on the last card.
    var hasShareButton: Bool {
        guard cardIndex != nil, let kind else { return false }
        return kind.isShareable && kind != .share
    }
}

/// When the person is looking, compared with the period of the recap.
enum RecapMoment: Equatable, Sendable {
    /// The period is running and it is not yet the evening.
    case soFar
    /// Today (or this week or month), from the chosen time on.
    case current
    case yesterday
    case earlier
}

/// What a touch on a story means.
enum RecapTouch: Equatable, Sendable {
    case next, previous, close
    /// A hold, or a movement too small to mean anything: the story just goes on.
    case resume
}

/// The signature visual of one comparison (recap brief, section 4).
enum RecapDrawing: Equatable, Sendable {
    /// Rings around the place. `laps` is the true number.
    case around(laps: Double)
    /// A line of light along the length, returning for every extra crossing.
    case across(crossings: Double)
    /// A level line rising to the person's height.
    case up
    case straightUp
    case straightDown
    /// A flat loop that stops just before it closes.
    case loop(fraction: Double)
    /// A line along a route, stopping at the true share of `count` times the size.
    case towards(fraction: Double)
}

enum RecapStory {
    // MARK: Pages

    /// Over 150 km in one day: the recap then holds only the number until the person says it is right.
    static func needsConfirmation(_ recap: Recap) -> Bool {
        !recap.isFinal && recap.cards.count == 1 && recap.cards[0].kind != .share
            && recap.number.metres > RecapAssembler.impossibleDayMetres
    }

    /// The stored cards in order, with a ride or swim comparison after card 2.
    static func pages(for recap: Recap) -> [RecapPage] {
        var pages: [RecapPage] = []
        for (index, card) in recap.cards.enumerated() {
            let content: RecapPage.Content
            switch card.payload {
            case .number(let summary): content = .number(summary)
            case .comparison(let result): content = .comparison(result)
            case .busiestHour(let hour, let metres, let share):
                content = .busiestHour(hour: hour, metres: metres, share: share)
            case .bestDay(let days, let metres, let share):
                guard !days.isEmpty else { continue }
                content = .bestDay(days: days, metres: metres, share: share)
            case .moverType(let type): content = .moverType(type, portion: card.portion)
            case .share(let result): content = .share(result)
            }
            pages.append(RecapPage(id: "\(recap.id)|\(card.kind.rawValue)", content: content, kind: card.kind, cardIndex: index))
        }
        let activities = (recap.activityComparisons ?? []).map {
            RecapPage(id: "\(recap.id)|activity|\($0.comparisonID)", content: .activity($0), kind: nil, cardIndex: nil)
        }
        if !activities.isEmpty, !needsConfirmation(recap) {
            let after = pages.firstIndex { $0.kind == .forComparison } ?? 0
            pages.insert(contentsOf: activities, at: min(after + 1, pages.count))
        }
        return pages
    }

    // MARK: Timing

    static let longestCard = 12.0

    /// At least four seconds, longer for longer text. `gesture` adds the time the drawing takes
    /// before its headline lands.
    static func duration(characters: Int, gesture: Bool) -> Double {
        let reading = max(Timing.cardMinimum, 1.5 + Double(characters) / 15)
        return min(reading + (gesture ? Timing.gesture : 0), longestCard)
    }

    /// Kept here so the pure rules need no design module.
    enum Timing {
        static let cardMinimum = 4.0
        /// The race plus the half second hold.
        static let gesture = 2.3
        static let tap = 0.3
    }

    // MARK: Touch

    /// Tap the leading third to go back and anywhere else to go on; hold to pause; swipe sideways
    /// to move; swipe down to close. `x` is measured from the left edge of the screen.
    static func touch(
        x: Double, width: Double, dx: Double, dy: Double, held: TimeInterval, rightToLeft: Bool
    ) -> RecapTouch {
        if dy > 100, dy > abs(dx) { return .close }
        if abs(dx) > 50, abs(dx) > abs(dy) {
            // Pulling the story towards the leading edge brings the next card.
            return (dx < 0) != rightToLeft ? .next : .previous
        }
        guard abs(dx) < 20, abs(dy) < 20, held < Timing.tap, width > 0 else { return .resume }
        let fromLeading = rightToLeft ? 1 - x / width : x / width
        return fromLeading < 1.0 / 3.0 ? .previous : .next
    }

    // MARK: Moment

    static func moment(
        of recap: Recap, today: DayStamp, time: TimeOfDay, readyAt: TimeOfDay, isExample: Bool
    ) -> RecapMoment {
        let evening = (time.hour, time.minute) >= (readyAt.hour, readyAt.minute)
        if recap.period.contains(today) {
            let lastDay = recap.period.last == today
            return isExample || (lastDay && (evening || recap.isFinal)) ? .current : .soFar
        }
        if recap.type == .day, recap.period.last == today.adding(days: -1) { return .yesterday }
        return .earlier
    }

    // MARK: Text helpers

    /// "5.2 km" into the big number and its small unit. A unit written before the number stays
    /// with it.
    static func split(number formatted: String) -> (value: String, unit: String?) {
        let text = formatted.trimmingCharacters(in: .whitespaces.union(CharacterSet(charactersIn: "\u{200E}\u{200F}\u{061C}")))
        guard let first = text.first, first.isNumber, let last = text.lastIndex(where: \.isNumber) else {
            return (text, nil)
        }
        let after = text.index(after: last)
        let unit = text[after...].trimmingCharacters(in: .whitespaces)
        return (String(text[..<after]), unit.isEmpty ? nil : unit)
    }

    /// Where the number goes in a whole sentence, so it can be drawn large on its own line.
    static let numberMarker = "\u{F000}"

    /// The words before and after the marker, and any punctuation that must stay on the number.
    static func split(headline: String) -> (before: String, punctuation: String, after: String) {
        guard let range = headline.range(of: numberMarker) else { return (headline, "", "") }
        let before = headline[..<range.lowerBound].trimmingCharacters(in: .whitespacesAndNewlines)
        var rest = headline[range.upperBound...]
        var punctuation = ""
        while let next = rest.first, ".,:;!?\u{3002}\u{3001}\u{FF01}\u{FF0C}\u{FF1A}\u{060C}\u{06D4}".contains(next) {
            punctuation.append(next)
            rest = rest.dropFirst()
        }
        var after = rest.trimmingCharacters(in: .whitespacesAndNewlines)
        // A stop left on its own, such as a danda or a full stop behind a direction mark, stays with
        // the number instead of taking a line to itself.
        if after.allSatisfy({
            $0.isPunctuation || $0.isWhitespace
                || $0.unicodeScalars.allSatisfy(\.properties.isDefaultIgnorableCodePoint)
        }) {
            punctuation += after.filter(\.isPunctuation)
            after = ""
        }
        return (before, punctuation, after)
    }

    /// The lime part of a comparison sentence: from the first of `names` found in it to the end,
    /// such as "Colosseum ten times.". Without a match, the last two words. Nil for scripts
    /// without spaces.
    static func lime(in sentence: String, names: [String]) -> String? {
        for name in names {
            var bare = Substring(name)
            for article in ["the ", "a ", "an "] where bare.lowercased().hasPrefix(article) {
                bare = bare.dropFirst(article.count)
                break
            }
            guard bare.count > 1,
                let found = sentence.range(of: String(bare), options: [.caseInsensitive, .diacriticInsensitive])
            else { continue }
            return String(sentence[found.lowerBound...])
        }
        let words = sentence.split(separator: " ", omittingEmptySubsequences: true)
        guard words.count > 3, let start = sentence.range(of: String(words[words.count - 2]), options: .backwards)
        else { return nil }
        return String(sentence[start.lowerBound...])
    }

    // MARK: Drawings

    /// Laps or crossings to draw, never contradicting the sentence: an "almost" never closes the
    /// last lap, and a reached count never falls short of it.
    static func laps(_ result: FactumCore.ComparisonResult) -> Double {
        guard result.size.millimetres > 0 else { return 0 }
        let laps = Double(result.covered.least.millimetres) / Double(result.size.millimetres)
        let count = Double(result.verdict.count)
        switch result.verdict.kind {
        case .almost: return min(max(laps, count - 0.5), count - 0.05)
        case .times, .about: return max(laps, count)
        case .moreThan: return max(laps, count + 0.05)
        case .none: return laps
        }
    }

    /// The share of "N times the size" that is drawn: full once the sentence says it was reached.
    static func fraction(_ result: FactumCore.ComparisonResult) -> Double {
        guard result.verdict.kind == .almost, result.verdict.count > 0 else { return 1 }
        return min(max(laps(result) / Double(result.verdict.count), 0), 0.99)
    }

    private static let loops: Set<String> = ["jp_yamanote_loop", "seoul_line_2_loop"]
    private static let lengths: Set<String> = [
        "across", "along", "bridge", "street", "water", "beach", "swim", "seaside", "winter",
    ]

    static func drawing(for row: Comparison, result: FactumCore.ComparisonResult) -> RecapDrawing {
        if row.metric == .climb { return .up }
        // "Straight up", "Stood on end" and "Straight down" lines are vertical pictures. The row's
        // source lines are English whatever the app's language.
        let line = row.lines.values.first ?? ""
        if line.hasPrefix("Straight down") { return .straightDown }
        if line.hasPrefix("Straight up") || line.hasPrefix("Stood on end") { return .straightUp }
        if loops.contains(row.id) {
            guard result.verdict.kind == .almost else { return .loop(fraction: 1) }
            // The last loop, stopping just before it closes.
            let last = laps(result) - Double(result.verdict.count - 1)
            return .loop(fraction: min(max(last, 0), 0.97))
        }
        if row.kind == "around" { return .around(laps: laps(result)) }
        if lengths.contains(row.kind), result.verdict.count <= 12 { return .across(crossings: laps(result)) }
        return .towards(fraction: fraction(result))
    }
}
