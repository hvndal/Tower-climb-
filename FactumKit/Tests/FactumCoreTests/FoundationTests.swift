import Foundation
import Testing

@testable import FactumCore

@Suite struct MeasureTests {
    @Test func personDistanceRoundsDown() {
        #expect(Length(personMetres: 256.2).millimetres == 256_200)
        #expect(Length(personMetres: 256.2009).millimetres == 256_200)
        #expect(Length(personMetres: -3).millimetres == 0)
        #expect(Length(personMetres: .infinity).millimetres == 0)
        #expect(Length(landmarkMetres: 48.4996).millimetres == 48_500)
    }

    @Test func flightsAreARange() {
        let range = LengthRange(flights: 16)
        #expect(range.least.millimetres == 48_000)
        #expect(range.most.millimetres == 48_768)
    }
}

@Suite struct DayStampTests {
    @Test func dayNumbers() {
        #expect(DayStamp(year: 2001, month: 1, day: 1).dayNumber == 0)
        #expect(DayStamp(year: 2000, month: 12, day: 31).dayNumber == -1)
        #expect(DayStamp(year: 2001, month: 3, day: 1).dayNumber == 59)
        #expect(DayStamp(year: 2004, month: 2, day: 29).adding(days: 1) == DayStamp(year: 2004, month: 3, day: 1))
    }

    @Test func roundTripsAndMatchesFoundation() {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = .gmt
        let reference = calendar.date(from: DateComponents(year: 2001, month: 1, day: 1, hour: 12))!
        for number in stride(from: -400, through: 12_000, by: 13) {
            let day = DayStamp(dayNumber: number)
            #expect(day.dayNumber == number)
            let date = reference.addingTimeInterval(Double(number) * 86_400)
            #expect(DayStamp(date: date, timeZone: .gmt) == day)
            #expect(calendar.component(.weekday, from: date) == day.weekday)
        }
    }

    @Test func weeks() {
        let tuesday = ExampleData.today
        #expect(tuesday.weekday == 3)
        let monday = CalendarContext(firstWeekday: 2)
        #expect(monday.weekStart(containing: tuesday) == DayStamp(year: 2026, month: 12, day: 21))
        #expect(CalendarContext(firstWeekday: 1).weekStart(containing: tuesday) == DayStamp(year: 2026, month: 12, day: 20))
        #expect(monday.weekNumber(containing: tuesday) == DayStamp(year: 2026, month: 12, day: 21).dayNumber / 7)
        #expect(monday.isLastDayOfWeek(DayStamp(year: 2026, month: 12, day: 27)))
        #expect(ActivityPeriod.month(containing: tuesday).dayCount == 31)
        #expect(DayStamp(iso: "2026-12-22") == tuesday)
        #expect(tuesday.description == "2026-12-22")
        #expect(tuesday.monthNumber == 311)
    }
}

@Suite struct ModelTests {
    @Test func bagHasElevenCardsAndCodes() throws {
        #expect(BagCard.standardBag.count == 11)
        #expect(BagCard.standardBag.filter { $0 == .home }.count == 2)
        let data = try JSONEncoder().encode(BagCard.standardBag)
        #expect(try JSONDecoder().decode([BagCard].self, from: data) == BagCard.standardBag)
    }

    @Test func comparisonRoundTripsWithLines() throws {
        var comparison = ExampleData.colosseumLap
        comparison.lines = [.almostMultiple: "You almost circled the Colosseum {n} times."]
        let data = try JSONEncoder().encode(comparison)
        #expect(String(decoding: data, as: UTF8.self).contains("\"almost_multiple\""))
        #expect(try JSONDecoder().decode(Comparison.self, from: data) == comparison)
    }

    /// The shape `FactumContent/Resources/comparisons.json` rows must have.
    @Test func decodesTheBundledRowShape() throws {
        let json = """
            {"id":"colosseum_lap","place":"Colosseum","subject":"Once round the outside","deck":"places","core":true,
             "metric":"distance","value":545000,"minimum":524000,"maximum":547000,"truth":"Disputed","use":"all",
             "lines":{"exact":"You circled the Colosseum.","almost_multiple":"You almost circled the Colosseum {n} times."},
             "detail":"","window":"both","regions":["IT"],"vivid":3,"shareOK":true,"wheelchairOK":true,
             "kind":"","source":"","note":"","fileOrder":0}
            """
        let comparison = try JSONDecoder().decode(Comparison.self, from: Data(json.utf8))
        #expect(comparison.value == Length(landmarkMetres: 545))
        #expect(comparison.lines[.almostMultiple] != nil)
        #expect(comparison.asOf == nil && comparison.photoID == nil)
    }

    @Test func verdictLabelsAndForms() {
        #expect(VerdictKind(testLabel: "almost N") == .almost)
        #expect(VerdictKind(testLabel: "none") == VerdictKind.none)
        #expect(Verdict(kind: .almost, count: 10).lineForm == .almostMultiple)
        #expect(Verdict(kind: .times, count: 1).lineForm == .exact)
        #expect(ComparisonKeys.line("colosseum_lap", .almostMultiple, .you) == "cmp.colosseum_lap.almost_multiple.you")
    }

    @Test func recapHistoryAndSettingsRoundTrip() throws {
        let recap = ExampleData.dayRecap()
        let history = DeckHistory(states: [.day: DeckState(seed: .max, remaining: BagCard.standardBag)])
        #expect(try JSONDecoder().decode(Recap.self, from: JSONEncoder().encode(recap)) == recap)
        #expect(try JSONDecoder().decode(DeckHistory.self, from: JSONEncoder().encode(history)) == history)
        #expect(recap.id == "day-2026-12-22")
    }

    @Test func entitlement() {
        let now = Date(timeIntervalSinceReferenceDate: 0)
        #expect(!Entitlement.free.isPro(at: now))
        #expect(Entitlement(plan: .yearly, expiresAt: now.addingTimeInterval(1)).isPro(at: now))
        #expect(!Entitlement(plan: .yearly, expiresAt: now).isPro(at: now))
        #expect(Entitlement(plan: .monthly, expiresAt: now, isInGracePeriod: true).isPro(at: now))
        #expect(ProPlan(productID: "tech.mander.factum.pro.sixmonths") == .sixMonths)
    }
}

@Suite struct SupportTests {
    @Test func missingKeyFallsBackToKey() {
        #expect(L10n.string("no.such.key") == "no.such.key")
        #expect(TextKey("no.such %@", [.string("x")]).resolved() == "no.such x")
        #expect(TextKey("n=%lld", [.int(7)]).resolved(locale: Locale(identifier: "en_US")) == "n=7")
    }

    @Test func launchOptions() {
        let options = LaunchOptions(arguments: ["app", "-factum.demo", "-factum.simulatedRun", "-factum.timeScale", "60", "-factum.seed", "18446744073709551615", "-factum.today", "2026-12-22"])
        #expect(options.isDemo && options.simulatedRun)
        #expect(options.timeScale == 60)
        #expect(options.seed == .max)
        #expect(options.today == ExampleData.today)
        #expect(LaunchOptions(arguments: []) == LaunchOptions())
    }

    @Test func sharedStore() {
        let store = SharedStore(suiteName: "factum.tests.\(UUID().uuidString)")
        #expect(store.todaySummary == nil)
        let summary = TodaySummary(day: ExampleData.today, metres: 5200, updatedAt: Date(timeIntervalSinceReferenceDate: 1))
        store.setTodaySummary(summary)
        #expect(store.todaySummary == summary)
        store.setPendingAction(.startRun)
        #expect(store.takePendingAction() == .startRun)
        #expect(store.takePendingAction() == nil)
        store.setTodaySummary(nil)
    }
}

@Suite struct FakeTests {
    private func haversine(_ a: LocationSample, _ b: LocationSample) -> Double {
        let radians = Double.pi / 180
        let dLat = (b.latitude - a.latitude) * radians
        let dLon = (b.longitude - a.longitude) * radians
        let h = pow(sin(dLat / 2), 2) + cos(a.latitude * radians) * cos(b.latitude * radians) * pow(sin(dLon / 2), 2)
        return 2 * 6_371_008.8 * asin(min(1, h.squareRoot()))
    }

    @Test func simulatedRouteIsLongEnough() {
        let samples = SimulatedRoute.samples(start: Date(timeIntervalSinceReferenceDate: 0))
        let total = zip(samples, samples.dropFirst()).reduce(0) { $0 + haversine($1.0, $1.1) }
        #expect(abs(total - SimulatedRoute.metres) < 10)
        #expect(total > 5300)
    }

    @Test func locationIsOffAfterStop() async {
        let source = SimulatedLocationSource(timeScale: 1000, samples: Array(SimulatedRoute.samples(start: Date()).prefix(3)))
        #expect(await source.isActive == false)
        var iterator = await source.updates().makeAsyncIterator()
        #expect(await source.isActive)
        #expect(await iterator.next() != nil)
        await source.stop()
        #expect(await source.isActive == false)
    }

    @Test func deniedLocationGivesNothing() async {
        let source = SimulatedLocationSource(authorization: .denied)
        var iterator = await source.updates().makeAsyncIterator()
        #expect(await iterator.next() == nil)
        #expect(await source.isActive == false)
    }

    @Test func finalRecapNeverChanges() async throws {
        let store: any FactumStore = InMemoryFactumStore()
        var recap = ExampleData.dayRecap()
        recap.isFinal = true
        try await store.save(recap)
        var changed = recap
        changed.contentVersion = 9
        try await store.save(changed)
        #expect(try await store.recap(id: recap.id) == recap)
    }

    @Test func exampleDay() async throws {
        let snapshot = ExampleData.daySnapshot()
        #expect(snapshot.hours.reduce(0) { $0 + $1.metres } == 5200)
        let health: any HealthDataSource = FakeHealthDataSource()
        let week = try await health.snapshot(for: .week(containing: ExampleData.today, calendar: CalendarContext()), calendar: CalendarContext())
        #expect(week.walkingRunningMetres == 38_400)
        #expect(week.flightsClimbed == 76)
    }
}
