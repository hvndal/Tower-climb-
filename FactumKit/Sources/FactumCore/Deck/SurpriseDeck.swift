import Foundation

/// How long rows stay away, counted in periods (days, weeks or months) of one recap type.
public enum RepeatRules {
    /// A row shown this many periods ago or less is not fresh.
    public static func noRepeatPeriods(_ type: RecapType) -> Int {
        switch type {
        case .day: 29
        case .week: 7
        case .month: 5
        }
    }

    /// A climb row that is not fresh may be used again after at least this many periods.
    public static func climbRepeatPeriods(_ type: RecapType) -> Int {
        switch type {
        case .day: 7
        case .week: 2
        case .month: 1
        }
    }
}

/// What the dealer did, for tests and diagnostics.
public struct DealOutcome: Hashable, Sendable {
    public var result: ComparisonResult
    /// The bag card used by card 2. Nil for the other slots and for the fallback.
    public var bagCard: BagCard?
    /// Card 2 came from the fallback, with the no-repeat rule dropped.
    public var usedFallback: Bool
}

/// The surprise deck of section 2. Deterministic: the same request and history give the same answer.
public struct SurpriseDeck: ComparisonDealing {
    /// Jokes that would be a dig on a quiet day.
    static let notOnQuietDays: Set<String> = ["sloth_day", "garden_snail_day", "snail_race_course"]
    static let quietDayMetres = 500.0
    static let oddOneDecks: Set<Deck> = [.creatures, .food, .science, .odd, .space, .deep]
    static let drawSize = 4

    private let evaluator = ComparisonEvaluator()

    public init() {}

    public func deal(_ request: DealRequest, from comparisons: [Comparison], history: inout DeckHistory) -> ComparisonResult? {
        outcome(request, from: comparisons, history: &history)?.result
    }

    public func outcome(_ request: DealRequest, from comparisons: [Comparison], history: inout DeckHistory) -> DealOutcome? {
        switch request.slot {
        case .comparison: dealMain(request, comparisons, &history)
        case .twist, .climb: dealClimb(request, comparisons, &history)
        case .oddOne: dealOddOne(request, comparisons, &history)
        }
    }

    /// A ride or a swim compared on its own, beside the recap's cards. It is not part of the bag,
    /// is not remembered, and never says "almost" (one "almost" headline per recap at most).
    public func activityComparison(
        _ request: DealRequest, from comparisons: [Comparison], keeping kept: String? = nil
    ) -> ComparisonResult? {
        let allowed = candidates(request, comparisons).filter { $0.verdict.kind != .almost }
        guard let pick = allowed.first(where: { $0.comparison.id == kept }) ?? draw(allowed, request) else { return nil }
        return ComparisonResult(comparison: pick.comparison, verdict: pick.verdict, covered: request.covered)
    }

    // MARK: Candidates

    private struct Candidate {
        var comparison: Comparison
        var verdict: Verdict
    }

    /// Whether a row may be shown at all to this person, whatever the distance.
    static func allows(_ row: Comparison, metric: ComparisonMetric, recapType: RecapType, region: String?, usesWheelchair: Bool) -> Bool {
        let rightMetric =
            row.metric == metric
            || (usesWheelchair && metric == .wheelchairDistance && row.metric == .distance)
            || (usesWheelchair && metric == .distance && row.metric == .wheelchairDistance)
        let isLocal = region.map { row.regions.contains($0) } ?? false
        return rightMetric && row.window.allows(recapType) && row.shareOK
            && (row.wheelchairOK || !usesWheelchair) && (row.core || isLocal)
    }

    private func candidates(_ request: DealRequest, _ comparisons: [Comparison]) -> [Candidate] {
        let quiet = request.recapType == .day && request.dailyMetres < Self.quietDayMetres
        return comparisons.compactMap { row in
            guard Self.allows(row, metric: request.metric, recapType: request.recapType, region: request.region,
                              usesWheelchair: request.usesWheelchair),
                !(quiet && Self.notOnQuietDays.contains(row.id))
            else { return nil }
            let verdict = evaluator.verdict(for: row, covered: request.covered)
            return verdict.isTrue ? Candidate(comparison: row, verdict: verdict) : nil
        }
    }

    // MARK: Sorting and drawing

    private func sorted(_ pool: [Candidate], recapType: RecapType) -> [Candidate] {
        func key(_ c: Candidate) -> [Int] {
            let multiples = c.comparison.use == .multiples
            let kind = c.verdict.kind
            return [
                recapType != .day && !multiples && c.verdict.count >= 4 ? 1 : 0,
                kind == .almost || kind == .times ? 0 : 1,
                c.comparison.hasPhoto ? 0 : 1,
                -c.comparison.vivid,
                kind == .almost ? 0 : 1,
                multiples ? 0 : c.verdict.count,
                c.comparison.fileOrder,
            ]
        }
        return pool.map { (key($0), $0) }.sorted { $0.0.lexicographicallyPrecedes($1.0) }.map(\.1)
    }

    private func draw(_ pool: [Candidate], _ request: DealRequest) -> Candidate? {
        let ordered = sorted(pool, recapType: request.recapType)
        guard !ordered.isEmpty else { return nil }
        let number = request.installSeed &+ UInt64(bitPattern: Int64(request.periodNumber))
        return ordered[Int(number % UInt64(min(Self.drawSize, ordered.count)))]
    }

    /// The one shown longest ago, ties in sort order.
    private func oldest(_ pool: [Candidate], _ lastShown: [String: Int], recapType: RecapType) -> Candidate? {
        sorted(pool, recapType: recapType).min {
            (lastShown[$0.comparison.id] ?? .min) < (lastShown[$1.comparison.id] ?? .min)
        }
    }

    // MARK: History

    private func lastShown(_ history: DeckHistory, _ type: RecapType) -> [String: Int] {
        var result: [String: Int] = [:]
        for entry in history.shown where entry.recapType == type {
            result[entry.comparisonID] = max(result[entry.comparisonID] ?? .min, entry.periodNumber)
        }
        return result
    }

    private func recentlyShown(_ history: DeckHistory, _ request: DealRequest) -> Set<String> {
        let limit = RepeatRules.noRepeatPeriods(request.recapType)
        return Set(
            history.shown.lazy
                .filter { $0.recapType == request.recapType && abs(request.periodNumber - $0.periodNumber) <= limit }
                .map(\.comparisonID))
    }

    /// The final card 2 of each earlier period, newest first. A replaced landmark does not count.
    private func earlierMainCards(_ history: DeckHistory, _ request: DealRequest) -> [ShownEntry] {
        var byPeriod: [Int: ShownEntry] = [:]
        for entry in history.shown
        where entry.recapType == request.recapType && entry.card == .forComparison && entry.periodNumber < request.periodNumber {
            byPeriod[entry.periodNumber] = entry
        }
        return byPeriod.keys.sorted(by: >).compactMap { byPeriod[$0] }
    }

    private func record(
        _ candidate: Candidate, _ request: DealRequest, card: RecapCardKind, bagCard: BagCard? = nil,
        fallback: Bool = false, _ history: inout DeckHistory
    ) -> DealOutcome {
        history.shown.append(
            ShownEntry(
                comparisonID: candidate.comparison.id, recapType: request.recapType, day: request.day,
                periodNumber: request.periodNumber, verdict: candidate.verdict.kind, card: card,
                deck: candidate.comparison.deck))
        return DealOutcome(
            result: ComparisonResult(comparison: candidate.comparison, verdict: candidate.verdict, covered: request.covered),
            bagCard: bagCard, usedFallback: fallback)
    }

    // MARK: Card 2

    private func dealMain(_ request: DealRequest, _ comparisons: [Comparison], _ history: inout DeckHistory) -> DealOutcome? {
        let earlier = earlierMainCards(history, request)
        let lastDeck = earlier.first?.deck
        var allowed = candidates(request, comparisons)
        if earlier.count >= 2, earlier[0].verdict == .almost, earlier[1].verdict == .almost {
            allowed.removeAll { $0.verdict.kind == .almost }
        }
        let recent = recentlyShown(history, request)
        let fresh = allowed.filter { !recent.contains($0.comparison.id) }

        var state: DeckState
        if let stored = history.states[request.recapType], stored.seed == request.installSeed {
            state = stored
        } else {
            state = DeckState(
                seed: request.installSeed, bagNumber: 0,
                remaining: BagCard.shuffledBag(installSeed: request.installSeed, recapType: request.recapType, bagNumber: 0))
        }

        func take(from bag: [BagCard]) -> (index: Int, candidate: Candidate)? {
            for (index, card) in bag.enumerated() {
                let pool: [Candidate]
                switch card {
                case .deck(let deck):
                    if deck == lastDeck { continue }
                    pool = fresh.filter { $0.comparison.deck == deck }
                case .home:
                    guard let region = request.region else { continue }
                    pool = fresh.filter { $0.comparison.regions.contains(region) && $0.comparison.deck != lastDeck }
                }
                if let candidate = draw(pool, request) { return (index, candidate) }
            }
            return nil
        }

        var found = take(from: state.remaining)
        if found == nil {
            state.bagNumber += 1
            state.remaining = BagCard.shuffledBag(
                installSeed: request.installSeed, recapType: request.recapType, bagNumber: state.bagNumber)
            found = take(from: state.remaining)
        }

        if let found {
            let card = state.remaining.remove(at: found.index)
            history.states[request.recapType] = state
            return record(found.candidate, request, card: .forComparison, bagCard: card, &history)
        }

        history.states[request.recapType] = state
        let pool = allowed.filter { $0.comparison.deck != lastDeck }
        guard let candidate = oldest(pool, lastShown(history, request.recapType), recapType: request.recapType) else { return nil }
        return record(candidate, request, card: .forComparison, fallback: true, &history)
    }

    // MARK: Twist and climb

    private func dealClimb(_ request: DealRequest, _ comparisons: [Comparison], _ history: inout DeckHistory) -> DealOutcome? {
        let card: RecapCardKind = request.slot == .twist ? .twist : .climb
        let allowed = candidates(request, comparisons).filter { $0.verdict.kind != .almost }

        let mainPlace = request.mainCard.flatMap { main in comparisons.first { $0.id == main.comparisonID }?.place }
        if let mainPlace,
            let same = sorted(allowed.filter { $0.comparison.place == mainPlace }, recapType: request.recapType).first {
            return record(same, request, card: card, &history)
        }

        let recent = recentlyShown(history, request)
        if let fresh = draw(allowed.filter { !recent.contains($0.comparison.id) }, request) {
            return record(fresh, request, card: card, &history)
        }
        let shown = lastShown(history, request.recapType)
        let gap = RepeatRules.climbRepeatPeriods(request.recapType)
        let rested = allowed.filter { candidate in shown[candidate.comparison.id].map { request.periodNumber - $0 >= gap } ?? true }
        guard let candidate = oldest(rested, shown, recapType: request.recapType) else { return nil }
        return record(candidate, request, card: card, &history)
    }

    // MARK: The odd one

    /// Two distance comparisons in one recap must differ by more than 5% in published size.
    static func clashes(_ row: Comparison, withMain main: ComparisonResult) -> Bool {
        row.id == main.comparisonID || 20 * abs(row.value.millimetres - main.size.millimetres) <= main.size.millimetres
    }

    private func dealOddOne(_ request: DealRequest, _ comparisons: [Comparison], _ history: inout DeckHistory) -> DealOutcome? {
        let mainDeck = request.mainCard.flatMap { main in comparisons.first { $0.id == main.comparisonID }?.deck }
        let allowed = candidates(request, comparisons).filter { candidate in
            guard candidate.verdict.kind != .almost,
                Self.oddOneDecks.contains(candidate.comparison.deck),
                candidate.comparison.deck != mainDeck
            else { return false }
            guard let main = request.mainCard else { return true }
            return !Self.clashes(candidate.comparison, withMain: main)
        }
        let recent = recentlyShown(history, request)
        let candidate =
            draw(allowed.filter { !recent.contains($0.comparison.id) }, request)
            ?? oldest(allowed, lastShown(history, request.recapType), recapType: request.recapType)
        guard let candidate else { return nil }
        return record(candidate, request, card: .oddOne, &history)
    }
}
