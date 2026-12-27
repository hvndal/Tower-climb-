import Foundation

/// Whether a period can be recapped, and if not, which message of section 6 applies.
public enum RecapAvailability: Hashable, Sendable {
    case ready
    /// "No movement data for Thursday." Never "you didn't move".
    case noData
    /// Under 1 m: "Only a little movement was recorded on Thursday."
    case tooLittle
    /// First week with fewer than 3 days of data. The value is the number of days with data.
    case notEnoughDays(Int)
    /// Over 150 km on foot in one day: ask before comparing. The value is that day's distance.
    case needsConfirmation(metres: Double)
}

/// The recaps of section 3 and the awkward days of section 6.
///
/// Cards of a day: yourNumber, forComparison, detail, twist, share.
/// Cards of a week: yourWeek, forComparison, bestDay, climb, yourType, oddOne, share.
/// Cards of a month (Pro): yourNumber, forComparison, climb, yourType, share.
/// A card whose data is missing or whose rule does not apply is left out.
public struct RecapAssembler: RecapAssembling {
    public static let minimumMetres = 1.0
    public static let smallDayMetres = 500.0
    public static let impossibleDayMetres = 150_000.0
    public static let busiestHourShare = 0.25
    public static let bestDayShare = 0.2
    public static let bestDayTie = 0.05
    public static let firstWeekDays = 3

    private let deck = SurpriseDeck()
    private let evaluator = ComparisonEvaluator()

    public init() {}

    // MARK: Availability

    public func availability(
        of snapshot: ActivitySnapshot, type: RecapType, calendar: CalendarContext, history: DeckHistory
    ) -> RecapAvailability {
        guard snapshot.hasData else { return .noData }
        guard snapshot.headlineMetres >= Self.minimumMetres else { return .tooLittle }
        let number = Self.periodNumber(type, first: snapshot.period.first, calendar: calendar)
        let isFirstWeek = type == .week && !history.shown.contains { $0.recapType == .week && $0.periodNumber < number }
        if isFirstWeek, !snapshot.days.isEmpty {
            let days = Self.daysWithData(snapshot)
            if days < Self.firstWeekDays { return .notEnoughDays(days) }
        }
        var biggestDay = snapshot.days.map { metres(of: $0, snapshot) }.max() ?? 0
        if type == .day { biggestDay = max(biggestDay, snapshot.headlineMetres) }
        if biggestDay > Self.impossibleDayMetres { return .needsConfirmation(metres: biggestDay) }
        return .ready
    }

    /// For "Your first 4 days: 18 km on foot." Nothing is ever extrapolated.
    public static func daysWithData(_ snapshot: ActivitySnapshot) -> Int {
        snapshot.days.filter {
            $0.walkingRunningMetres > 0 || $0.wheelchairMetres > 0 || $0.steps > 0 || $0.flightsClimbed > 0
        }.count
    }

    /// Day number, week number or month number.
    public static func periodNumber(_ type: RecapType, first: DayStamp, calendar: CalendarContext) -> Int {
        switch type {
        case .day: first.dayNumber
        case .week: calendar.weekNumber(containing: first)
        case .month: first.monthNumber
        }
    }

    // MARK: Assembly

    public func recap(_ request: RecapRequest, catalog: any ContentCatalog, history: inout DeckHistory) -> Recap? {
        let snapshot = request.snapshot
        let type = request.type
        let existing = request.existing.flatMap { $0.type == type && $0.period.first == snapshot.period.first ? $0 : nil }
        // A final recap is stored once and never changes.
        if let existing, existing.isFinal { return existing }

        let wheelchair = snapshot.usesWheelchair
        let number = summary(snapshot)

        func build(_ cards: [RecapCard], isFinal: Bool, activities: [ComparisonResult] = []) -> Recap {
            Recap(
                type: type, period: snapshot.period, cards: cards, number: number, isFinal: isFinal,
                generatedAt: request.now, contentVersion: catalog.version,
                activityComparisons: activities.isEmpty ? nil : activities)
        }
        let numberCard = RecapCard(kind: type == .week ? .yourWeek : .yourNumber, payload: .number(number))

        switch availability(of: snapshot, type: type, calendar: request.calendar, history: history) {
        case .noData, .tooLittle, .notEnoughDays: return nil
        case .needsConfirmation:
            // The number alone, and never stored as final, until the person says it is right.
            if !request.confirmedBigNumber { return build([numberCard], isFinal: false) }
        case .ready: break
        }

        let rows = catalog.comparisons
        let periodNumber = Self.periodNumber(type, first: snapshot.period.first, calendar: request.calendar)
        let distance = LengthRange(personMetres: snapshot.headlineMetres)
        let metric: ComparisonMetric = wheelchair ? .wheelchairDistance : .distance

        func deal(_ slot: ComparisonSlot, _ metric: ComparisonMetric, _ covered: LengthRange, main: ComparisonResult?) -> DealRequest {
            DealRequest(
                slot: slot, recapType: type, metric: metric, covered: covered, day: snapshot.period.first,
                periodNumber: periodNumber, installSeed: request.installSeed, region: request.region,
                usesWheelchair: wheelchair, dailyMetres: snapshot.headlineMetres, mainCard: main)
        }

        /// The landmark already on this card, judged again against the new figures. Nil if it has
        /// no true verdict any more (or one that this card may not show).
        func kept(_ kind: RecapCardKind, _ metric: ComparisonMetric, _ covered: LengthRange, almostAllowed: Bool) -> (Comparison, ComparisonResult)? {
            guard let id = existing?.card(kind)?.payload.comparisonResult?.comparisonID,
                let row = rows.first(where: { $0.id == id }),
                SurpriseDeck.allows(row, metric: metric, recapType: type, region: request.region, usesWheelchair: wheelchair),
                // A tiny morning's "so many bananas" must not stay once the day has grown.
                !(row.use == .multiples && (existing?.number.metres ?? 0) < Self.smallDayMetres
                    && snapshot.headlineMetres >= Self.smallDayMetres)
            else { return nil }
            let verdict = evaluator.verdict(for: row, covered: covered)
            guard verdict.isTrue, almostAllowed || verdict.kind != .almost else { return nil }
            return (row, ComparisonResult(comparison: row, verdict: verdict, covered: covered))
        }

        /// Keeps the history in step with a kept card, so the "almost" rule sees the final verdict.
        func remember(_ row: Comparison, _ result: ComparisonResult, card: RecapCardKind, history: inout DeckHistory) {
            let index = history.shown.lastIndex {
                $0.recapType == type && $0.periodNumber == periodNumber && $0.card == card && $0.comparisonID == row.id
            }
            if let index {
                history.shown[index].verdict = result.verdict.kind
            } else {
                history.shown.append(
                    ShownEntry(
                        comparisonID: row.id, recapType: type, day: snapshot.period.first, periodNumber: periodNumber,
                        verdict: result.verdict.kind, card: card, deck: row.deck))
            }
        }

        // Card 2.
        let main: ComparisonResult?
        if let (row, result) = kept(.forComparison, metric, distance, almostAllowed: true) {
            remember(row, result, card: .forComparison, history: &history)
            main = result
        } else {
            main = deck.deal(deal(.comparison, metric, distance, main: nil), from: rows, history: &history)
        }

        var cards = [numberCard]
        if let main { cards.append(RecapCard(kind: .forComparison, payload: .comparison(main))) }

        let smallDay = type == .day && snapshot.headlineMetres < Self.smallDayMetres

        // The climb: "the twist" of a day, "the climb" of a week or month.
        var climb: RecapCard?
        if !smallDay, !wheelchair, snapshot.flightsClimbed > 0 {
            let kind: RecapCardKind = type == .day ? .twist : .climb
            let flights = LengthRange(flights: snapshot.flightsClimbed)
            var result: ComparisonResult?
            if let (row, old) = kept(kind, .climb, flights, almostAllowed: false) {
                remember(row, old, card: kind, history: &history)
                result = old
            } else {
                let slot: ComparisonSlot = type == .day ? .twist : .climb
                result = deck.deal(deal(slot, .climb, flights, main: main), from: rows, history: &history)
            }
            climb = result.map { RecapCard(kind: kind, payload: .comparison($0)) }
        }

        switch type {
        case .day:
            if !smallDay {
                if let detail = busiestHour(snapshot) { cards.append(detail) }
                if let climb { cards.append(climb) }
            }
        case .week:
            if let best = bestDay(snapshot) { cards.append(best) }
            if let climb { cards.append(climb) }
            if let mover = moverType(snapshot, calendar: request.calendar) { cards.append(mover) }
            var odd: ComparisonResult?
            if let (row, old) = kept(.oddOne, metric, distance, almostAllowed: false),
                main.map({ !clashesWithMain(row, $0, rows) }) ?? true {
                remember(row, old, card: .oddOne, history: &history)
                odd = old
            } else {
                odd = deck.deal(deal(.oddOne, metric, distance, main: main), from: rows, history: &history)
            }
            if let odd { cards.append(RecapCard(kind: .oddOne, payload: .comparison(odd))) }
        case .month:
            if let climb { cards.append(climb) }
            if let mover = moverType(snapshot, calendar: request.calendar) { cards.append(mover) }
        }
        cards.append(RecapCard(kind: .share, payload: .share(main)))

        // A ride or a swim gets its own comparison, only when Health has the data.
        var activities: [ComparisonResult] = []
        for (other, value) in [(ComparisonMetric.cycle, snapshot.cyclingMetres), (.swim, snapshot.swimmingMetres)] where value > 0 {
            let keptID = existing?.activityComparisons?.first { result in
                rows.first { $0.id == result.comparisonID }?.metric == other
            }?.comparisonID
            let request = deal(.comparison, other, LengthRange(personMetres: value), main: main)
            if let result = deck.activityComparison(request, from: rows, keeping: keptID) { activities.append(result) }
        }

        return build(cards, isFinal: request.isFinal, activities: activities)
    }

    // MARK: Late data

    /// Watch data arrived after the recap became final. The saved recap stays; offer "Updated".
    public func hasNewerData(than stored: Recap, snapshot: ActivitySnapshot) -> Bool {
        stored.isFinal && stored.period.first == snapshot.period.first && summary(snapshot) != stored.number
    }

    /// The "Updated" version of a saved recap, keeping its landmarks where they are still true.
    public func updated(_ stored: Recap, request: RecapRequest, catalog: any ContentCatalog, history: inout DeckHistory) -> Recap? {
        var draft = stored
        draft.isFinal = false
        var request = request
        request.existing = draft
        request.isFinal = true
        return recap(request, catalog: catalog, history: &history)
    }

    // MARK: Cards

    /// Wheelchair users get pushes, never steps or flights.
    private func summary(_ snapshot: ActivitySnapshot) -> NumberSummary {
        let wheelchair = snapshot.usesWheelchair
        return NumberSummary(
            metres: snapshot.headlineMetres, steps: wheelchair ? 0 : snapshot.steps,
            flights: wheelchair ? 0 : snapshot.flightsClimbed,
            wheelchairPushes: wheelchair ? snapshot.wheelchairPushes : 0, usesWheelchair: wheelchair)
    }

    private func metres(of day: DayTotals, _ snapshot: ActivitySnapshot) -> Double {
        snapshot.usesWheelchair ? day.wheelchairMetres : day.walkingRunningMetres
    }

    private func clashesWithMain(_ row: Comparison, _ main: ComparisonResult, _ rows: [Comparison]) -> Bool {
        SurpriseDeck.clashes(row, withMain: main) || rows.first { $0.id == main.comparisonID }?.deck == row.deck
    }

    /// `hours` hold the headline distance (wheelchair distance for wheelchair users).
    private func busiestHour(_ snapshot: ActivitySnapshot) -> RecapCard? {
        guard !snapshot.timeZoneChanged, snapshot.headlineMetres > 0 else { return nil }
        var byHour: [Int: Double] = [:]
        for bucket in snapshot.hours { byHour[bucket.hour, default: 0] += bucket.metres }
        guard let best = byHour.sorted(by: { $0.key < $1.key }).max(by: { $0.value < $1.value }) else { return nil }
        let share = best.value / snapshot.headlineMetres
        guard share >= Self.busiestHourShare else { return nil }
        return RecapCard(kind: .detail, payload: .busiestHour(hour: best.key, metres: best.value, share: min(1, share)))
    }

    /// Both days are named when two are within 5% of each other. With three or more that close
    /// there is no best day, so the card is left out.
    private func bestDay(_ snapshot: ActivitySnapshot) -> RecapCard? {
        let days = snapshot.days.map { (day: $0.day, metres: metres(of: $0, snapshot)) }
        let total = days.reduce(0) { $0 + $1.metres }
        guard let best = days.map(\.metres).max(), best > 0, best / total >= Self.bestDayShare else { return nil }
        let top = days.filter { $0.metres >= best * (1 - Self.bestDayTie) }.map(\.day).sorted()
        guard top.count <= 2 else { return nil }
        return RecapCard(kind: .bestDay, payload: .bestDay(days: top, metres: best, share: best / total))
    }

    /// "Your type": the first match wins, and it only ever says when, never how good.
    private func moverType(_ snapshot: ActivitySnapshot, calendar: CalendarContext) -> RecapCard? {
        func card(_ type: MoverType, _ portion: Double) -> RecapCard {
            RecapCard(kind: .yourType, payload: .moverType(type), portion: portion)
        }
        let byClock = snapshot.hours.reduce(0) { $0 + $1.metres }
        if !snapshot.timeZoneChanged, byClock > 0 {
            func portion(_ hours: Range<Int>) -> Double {
                snapshot.hours.filter { hours.contains($0.hour) }.reduce(0) { $0 + $1.metres } / byClock
            }
            let evening = portion(17..<24)
            if evening >= 0.5 { return card(.lastLight, evening) }
            let morning = portion(0..<10)
            if morning >= 0.5 { return card(.firstLight, morning) }
            let lunch = portion(11..<14)
            if lunch >= 0.35 { return card(.lunchBreak, lunch) }
        }
        let byDay = snapshot.days.reduce(0) { $0 + metres(of: $1, snapshot) }
        guard byDay > 0 else { return nil }
        let weekend = snapshot.days.filter { calendar.weekendDays.contains($0.day.weekday) }
            .reduce(0) { $0 + metres(of: $1, snapshot) } / byDay
        return weekend >= 0.5 ? card(.weekend, weekend) : nil
    }
}
