import Foundation
import Testing

@testable import FactumCore

private let calendar = CalendarContext(firstWeekday: 2, weekendDays: [1, 7], timeZoneIdentifier: "GMT")
/// A Monday.
private let monday = DayStamp(iso: "2026-03-02")!
private let now = Date(timeIntervalSinceReferenceDate: 800_000_000)

private func day(
    _ metres: Double, on date: DayStamp = monday, flights: Int = 0, hours: [HourBucket] = [], wheelchair: Bool = false,
    cycling: Double = 0, swimming: Double = 0, timeZoneChanged: Bool = false
) -> ActivitySnapshot {
    ActivitySnapshot(
        period: .day(date), usesWheelchair: wheelchair, walkingRunningMetres: wheelchair ? 0 : metres,
        wheelchairMetres: wheelchair ? metres : 0, wheelchairPushes: wheelchair ? 2000 : 0, steps: wheelchair ? 0 : Int(metres * 1.3),
        flightsClimbed: flights, cyclingMetres: cycling, swimmingMetres: swimming, hours: hours, timeZoneChanged: timeZoneChanged)
}

private func week(
    _ daily: [Double], start: DayStamp = monday, flights: Int = 0, hours: [HourBucket] = [], wheelchair: Bool = false,
    timeZoneChanged: Bool = false
) -> ActivitySnapshot {
    let days = daily.enumerated().map {
        DayTotals(
            day: start.adding(days: $0.offset), walkingRunningMetres: wheelchair ? 0 : $0.element,
            wheelchairMetres: wheelchair ? $0.element : 0, steps: Int($0.element))
    }
    let total = daily.reduce(0, +)
    return ActivitySnapshot(
        period: .week(containing: start, calendar: calendar), usesWheelchair: wheelchair,
        walkingRunningMetres: wheelchair ? 0 : total, wheelchairMetres: wheelchair ? total : 0, steps: Int(total),
        flightsClimbed: flights, hours: hours, days: days, timeZoneChanged: timeZoneChanged)
}

private func request(
    _ snapshot: ActivitySnapshot, type: RecapType = .day, seed: UInt64 = 7, region: String = "US", existing: Recap? = nil,
    isFinal: Bool = false, confirmed: Bool = false
) -> RecapRequest {
    RecapRequest(
        type: type, snapshot: snapshot, calendar: calendar, installSeed: seed, region: region, existing: existing,
        isFinal: isFinal, now: now, confirmedBigNumber: confirmed)
}

private func assemble(_ request: RecapRequest, history: inout DeckHistory) -> Recap? {
    RecapAssembler().recap(request, catalog: TestCatalog(), history: &history)
}

private func assemble(_ request: RecapRequest) -> Recap? {
    var history = DeckHistory()
    return assemble(request, history: &history)
}

private func kinds(_ recap: Recap?) -> [RecapCardKind] { recap?.cards.map(\.kind) ?? [] }

private func shown(_ recap: Recap?, _ kind: RecapCardKind) -> ComparisonResult? {
    recap?.card(kind)?.payload.comparisonResult
}

@Suite struct EngineAwkwardDayTests {
    private func availability(_ snapshot: ActivitySnapshot, _ type: RecapType = .day) -> RecapAvailability {
        RecapAssembler().availability(of: snapshot, type: type, calendar: calendar, history: DeckHistory())
    }

    @Test func noData() {
        #expect(availability(day(0)) == .noData)
        #expect(assemble(request(day(0))) == nil)
    }

    @Test func under100Metres() {
        #expect(availability(day(99.9)) == .tooLittle)
        #expect(assemble(request(day(99.9))) == nil)
        #expect(assemble(request(day(100))) != nil)
    }

    @Test func smallDayHasThreeCards() {
        let hours = [HourBucket(hour: 9, metres: 300, steps: 400)]
        let recap = assemble(request(day(300, flights: 6, hours: hours)))
        #expect(kinds(recap) == [.yourNumber, .forComparison, .share])
    }

    @Test func fullDayHasFiveCardsInOrder() {
        let hours = [HourBucket(hour: 18, metres: 2000, steps: 2600), HourBucket(hour: 9, metres: 3200, steps: 4000)]
        let recap = assemble(request(day(5200, flights: 16, hours: hours), isFinal: true))
        #expect(kinds(recap) == [.yourNumber, .forComparison, .detail, .twist, .share])
        #expect(recap?.isFinal == true)
        #expect(recap?.card(.share)?.payload == .share(shown(recap, .forComparison)))
    }

    @Test func detailNeedsAQuarterOfTheDayInOneHour() {
        let flat = (0..<10).map { HourBucket(hour: 8 + $0, metres: 500, steps: 650) }
        #expect(!kinds(assemble(request(day(5000, hours: flat)))).contains(.detail))
        let quarter = [HourBucket(hour: 18, metres: 1250, steps: 1600)] + flat
        #expect(kinds(assemble(request(day(5000, hours: quarter)))).contains(.detail))
    }

    @Test func noFlightsSkipsTheClimb() {
        #expect(!kinds(assemble(request(day(5200)))).contains(.twist))
        #expect(!kinds(assemble(request(week([5000, 6000, 7000], flights: 0), type: .week))).contains(.climb))
    }

    @Test func firstWeekNeedsThreeDays() {
        let two = week([9000, 9000, 0, 0, 0, 0, 0])
        #expect(availability(two, .week) == .notEnoughDays(2))
        #expect(assemble(request(two, type: .week)) == nil)
        let four = week([4000, 5000, 4000, 5000])
        #expect(availability(four, .week) == .ready)
        #expect(assemble(request(four, type: .week))?.number.metres == 18000)
        // After the first week the rule no longer applies.
        var history = DeckHistory()
        _ = assemble(request(four, type: .week), history: &history)
        let next = week([9000, 9000], start: monday.adding(days: 7))
        #expect(assemble(request(next, type: .week), history: &history) != nil)
    }

    @Test func impossibleNumbersAskFirst() {
        #expect(availability(day(160_000)) == .needsConfirmation(metres: 160_000))
        var history = DeckHistory()
        let held = assemble(request(day(160_000), isFinal: true), history: &history)
        #expect(kinds(held) == [.yourNumber])
        #expect(held?.isFinal == false)
        #expect(history.shown.isEmpty)
        #expect(kinds(assemble(request(day(160_000), confirmed: true))).contains(.share))
        #expect(availability(week([160_000, 5000, 5000]), .week) == .needsConfirmation(metres: 160_000))
        // A big week of normal days is fine.
        #expect(availability(week(Array(repeating: 30_000, count: 7)), .week) == .ready)
    }

    @Test func wheelchairModeUsesPushesAndNeverStepsOrFlights() throws {
        for seed in UInt64(0)..<12 {
            let recap = try #require(assemble(request(day(5200, flights: 4, wheelchair: true), seed: seed, region: "GB")))
            #expect(recap.number.usesWheelchair)
            #expect(recap.number.steps == 0 && recap.number.flights == 0)
            #expect(recap.number.wheelchairPushes == 2000 && recap.number.metres == 5200)
            #expect(!kinds(recap).contains(.twist))
            for card in recap.cards {
                guard let result = card.payload.comparisonResult else { continue }
                let row = try #require(BriefData.byID[result.comparisonID])
                #expect(row.wheelchairOK, "\(row.id)")
            }
        }
    }

    @Test func rideAndSwimGetTheirOwnComparison() {
        let recap = assemble(request(day(5200, cycling: 40_000, swimming: 1000)))
        #expect(recap?.number.metres == 5200)
        for result in recap?.activityComparisons ?? [] {
            let metric = BriefData.byID[result.comparisonID]?.metric
            #expect(metric == .cycle || metric == .swim)
            #expect(result.verdict.isTrue && result.verdict.kind != .almost)
        }
        #expect(recap?.activityComparisons?.isEmpty == false)
        #expect(assemble(request(day(5200)))?.activityComparisons == nil)
    }

    @Test func timeZoneChangeHidesHourCards() {
        let hours = [HourBucket(hour: 19, metres: 5200, steps: 6000)]
        #expect(!kinds(assemble(request(day(5200, hours: hours, timeZoneChanged: true)))).contains(.detail))
        let moved = week([8000, 8000, 8000, 8000, 8000, 0, 0], hours: hours, timeZoneChanged: true)
        #expect(assemble(request(moved, type: .week))?.card(.yourType) == nil)
    }

    @Test func finalRecapNeverChangesAndOffersUpdated() throws {
        var history = DeckHistory()
        let saved = try #require(assemble(request(day(5200, flights: 16), isFinal: true), history: &history))
        let late = day(9800, flights: 16)
        #expect(assemble(request(late, existing: saved), history: &history) == saved)
        let assembler = RecapAssembler()
        #expect(assembler.hasNewerData(than: saved, snapshot: late))
        #expect(!assembler.hasNewerData(than: saved, snapshot: day(5200, flights: 16)))
        let updated = try #require(assembler.updated(saved, request: request(late), catalog: TestCatalog(), history: &history))
        #expect(updated.number.metres == 9800 && updated.isFinal)
    }
}

@Suite struct EngineProvisionalTests {
    @Test func reopeningKeepsTheLandmarkAndRefreshesTheVerdict() throws {
        var history = DeckHistory()
        let first = try #require(assemble(request(day(5200, flights: 16)), history: &history))
        let entries = history.shown.count
        let again = try #require(assemble(request(day(5200, flights: 16), existing: first), history: &history))
        #expect(again.cards == first.cards)
        #expect(history.shown.count == entries)

        let id = try #require(shown(first, .forComparison)?.comparisonID)
        let row = try #require(BriefData.byID[id])
        let grown = day(5210, flights: 16)
        let verdict = ComparisonEvaluator().verdict(for: row, covered: LengthRange(personMetres: 5210))
        let later = try #require(assemble(request(grown, existing: first), history: &history))
        if verdict.isTrue {
            #expect(shown(later, .forComparison)?.comparisonID == id)
            #expect(shown(later, .forComparison)?.verdict == verdict)
        }
    }

    @Test func aRowThatStopsBeingTrueIsReplacedAndStaysInHistory() throws {
        var history = DeckHistory()
        let first = try #require(assemble(request(day(1100)), history: &history))
        let id = try #require(shown(first, .forComparison)?.comparisonID)
        let row = try #require(BriefData.byID[id])
        // Find a later total at which the first row has nothing true to say.
        let metres = try #require(
            stride(from: 1200.0, to: 60_000, by: 37).first {
                !ComparisonEvaluator().verdict(for: row, covered: LengthRange(personMetres: $0)).isTrue
            })
        let later = try #require(assemble(request(day(metres), existing: first), history: &history))
        #expect(shown(later, .forComparison)?.comparisonID != id)
        #expect(history.shown.contains { $0.comparisonID == id })
    }
}

@Suite struct EngineWeekAndMonthTests {
    private let evening = [HourBucket(hour: 18, metres: 6100, steps: 1), HourBucket(hour: 8, metres: 3900, steps: 1)]

    @Test func weekCardsInOrder() throws {
        let snapshot = week([4000, 5000, 4400, 5000, 5000, 9000, 6000], flights: 76, hours: evening)
        let recap = try #require(assemble(request(snapshot, type: .week)))
        #expect(kinds(recap) == [.yourWeek, .forComparison, .bestDay, .climb, .yourType, .oddOne, .share])
        #expect(recap.card(.bestDay)?.payload == .bestDay(days: [monday.adding(days: 5)], metres: 9000, share: 9000 / 38400))
        #expect(recap.card(.yourType)?.payload == .moverType(.lastLight))
        #expect(recap.card(.yourType)?.portion == 0.61)
        let odd = try #require(shown(recap, .oddOne))
        let main = try #require(shown(recap, .forComparison))
        #expect(odd.verdict.kind != .almost)
        #expect(!SurpriseDeck.clashes(try #require(BriefData.byID[odd.comparisonID]), withMain: main))
        #expect(BriefData.byID[odd.comparisonID]?.deck != BriefData.byID[main.comparisonID]?.deck)
        #expect(shown(recap, .climb)?.verdict.kind != .almost)
    }

    @Test func bestDayNamesTwoCloseDaysAndSkipsFlatWeeks() {
        let close = assemble(request(week([9000, 8800, 3000, 3000, 3000, 3000, 3000]), type: .week))
        #expect(
            close?.card(.bestDay)?.payload == .bestDay(days: [monday, monday.adding(days: 1)], metres: 9000, share: 9000 / 32800))
        #expect(assemble(request(week(Array(repeating: 5000, count: 7)), type: .week))?.card(.bestDay) == nil)
        #expect(assemble(request(week([10000, 9900, 9800, 9700, 9600]), type: .week))?.card(.bestDay) == nil)
    }

    @Test func moverTypeFirstMatchWins() {
        func type(_ hours: [(Int, Double)], _ daily: [Double] = [5000, 5000, 5000, 5000, 5000, 0, 0]) -> RecapCardPayload? {
            let buckets = hours.map { HourBucket(hour: $0.0, metres: $0.1, steps: 0) }
            return assemble(request(week(daily, hours: buckets), type: .week))?.card(.yourType)?.payload
        }
        #expect(type([(17, 50), (9, 50)]) == .moverType(.lastLight))
        #expect(type([(9, 50), (15, 50)]) == .moverType(.firstLight))
        #expect(type([(11, 35), (15, 45), (9, 20)]) == .moverType(.lunchBreak))
        #expect(type([(15, 100)], [3000, 3000, 3000, 3000, 3000, 8000, 8000]) == .moverType(.weekend))
        #expect(type([(15, 100)]) == nil)
    }

    @Test func monthCards() throws {
        let start = DayStamp(iso: "2026-03-01")!
        let days = (0..<31).map { DayTotals(day: start.adding(days: $0), walkingRunningMetres: 6000, steps: 8000) }
        let snapshot = ActivitySnapshot(
            period: .month(containing: start), walkingRunningMetres: 186_000, steps: 248_000, flightsClimbed: 300,
            hours: evening, days: days)
        let recap = try #require(assemble(request(snapshot, type: .month)))
        #expect(kinds(recap) == [.yourNumber, .forComparison, .climb, .yourType, .share])
    }
}

@Suite struct EngineSimulationTests {
    /// 60 days of ordinary and uneven days: no repeat within 30 days at normal distances, never
    /// the same deck twice in a row, never three "almost" headlines running, never "almost" on a twist.
    @Test(arguments: ["JP", "US", "DE"])
    func sixtyDays(region: String) throws {
        for seed in [UInt64(1), 7, 42, 12_345, .max] {
            var history = DeckHistory()
            var random = SplitMix64(state: seed ^ 99)
            var cards: [(id: String, deck: Deck, kind: VerdictKind, normal: Bool)] = []
            for n in 0..<60 {
                let metres = Double(800 + random.next() % 11_000)
                let flights = Int(random.next() % 25)
                let recap = try #require(
                    assemble(
                        request(day(metres, on: monday.adding(days: n), flights: flights), seed: seed, region: region, isFinal: true),
                        history: &history), "\(region) day \(n)")
                let result = try #require(shown(recap, .forComparison), "\(region) day \(n): \(metres) m has no card 2")
                let row = try #require(BriefData.byID[result.comparisonID])
                cards.append((row.id, row.deck, result.verdict.kind, (2000...12_000).contains(metres)))
                #expect(shown(recap, .twist)?.verdict.kind != .almost)
                #expect(row.shareOK && (row.core || row.regions.contains(region)))
                let again = ComparisonEvaluator().verdict(for: row, covered: LengthRange(personMetres: metres))
                #expect(again == result.verdict)
            }
            for (n, card) in cards.enumerated() where n > 0 {
                #expect(card.deck != cards[n - 1].deck, "\(region) \(seed) day \(n) repeats deck \(card.deck)")
                if n > 1 {
                    #expect(!(card.kind == .almost && cards[n - 1].kind == .almost && cards[n - 2].kind == .almost))
                }
                if card.normal {
                    let recent = cards[max(0, n - 29)..<n].map(\.id)
                    #expect(!recent.contains(card.id), "\(region) \(seed) day \(n) repeats \(card.id)")
                }
            }
        }
    }

    @Test(arguments: ["JP", "US", "DE"])
    func twentyWeeks(region: String) throws {
        var history = DeckHistory()
        var random = SplitMix64(state: 5)
        var previous: Deck?
        for n in 0..<20 {
            let daily = (0..<7).map { _ in Double(1500 + random.next() % 9000) }
            let snapshot = week(daily, start: monday.adding(days: 7 * n), flights: Int(random.next() % 90))
            let recap = try #require(assemble(request(snapshot, type: .week, region: region, isFinal: true), history: &history))
            let main = try #require(shown(recap, .forComparison))
            let deck = BriefData.byID[main.comparisonID]?.deck
            #expect(deck != previous)
            previous = deck
            if let odd = shown(recap, .oddOne) {
                #expect(odd.verdict.kind != .almost)
                #expect(!SurpriseDeck.clashes(try #require(BriefData.byID[odd.comparisonID]), withMain: main))
            }
            #expect(shown(recap, .climb)?.verdict.kind != .almost)
        }
    }
}
