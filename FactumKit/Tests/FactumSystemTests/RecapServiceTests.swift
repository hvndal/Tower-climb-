import FactumContent
import FactumCore
import Foundation
import Testing

@testable import FactumSystem

@Suite struct RecapServiceTests {
    let catalog: BundledCatalog
    let store = InMemoryFactumStore()
    let service: RecapService

    init() throws {
        catalog = try BundledCatalog.load(language: "en")
        service = RecapService(store: store, catalog: catalog)
    }

    func request(
        _ type: RecapType = .day, metres: Double = 5200, day: DayStamp = Fixtures.today, today: DayStamp = Fixtures.today,
        confirmed: Bool = false
    ) -> RecapService.Request {
        var snapshot = type == .week ? ExampleData.weekSnapshot(containing: day) : ExampleData.daySnapshot(on: day)
        if type == .day {
            snapshot.walkingRunningMetres = metres
            snapshot.days = [DayTotals(day: day, walkingRunningMetres: metres)]
        }
        return RecapService.Request(
            type: type, snapshot: snapshot, today: today, calendar: Fixtures.calendar, installSeed: 1,
            confirmedBigNumber: confirmed, now: Fixtures.date(today, hour: 19))
    }

    @Test func anOpenDayIsProvisionalAndKeepsItsCard() async {
        let first = await service.open(request()).recap
        let again = await service.open(request(metres: 5300)).recap
        #expect(first?.isFinal == false)
        let id = first?.card(.forComparison)?.payload.comparisonResult?.comparisonID
        #expect(id != nil)
        // Kept while it is still true.
        if let row = id.flatMap({ catalog.comparison(id: $0) }),
            ComparisonEvaluator().verdict(for: row, covered: LengthRange(personMetres: 5300)).isTrue {
            #expect(again?.card(.forComparison)?.payload.comparisonResult?.comparisonID == id)
        }
    }

    @Test func aPastDayIsStoredOnceAndOfferedAsUpdated() async throws {
        let first = await service.open(request(day: Fixtures.yesterday))
        #expect(first.recap?.isFinal == true)
        let history = await store.deckHistory()
        let second = await service.open(request(metres: 9000, day: Fixtures.yesterday))
        guard case .recap(let stored, let hasUpdate) = second else {
            Issue.record("expected a recap, got \(second)")
            return
        }
        #expect(hasUpdate)
        #expect(stored == first.recap)

        let updated = await service.updated(stored, request: request(metres: 9000, day: Fixtures.yesterday))
        #expect(updated?.number.metres == 9000)
        // Neither the saved recap nor the deck moved.
        #expect(await store.recap(id: stored.id) == first.recap)
        #expect(await store.deckHistory() == history)
    }

    @Test func quietAndEmptyDaysDrawNothing() async {
        let quiet = await service.open(request(metres: 0.5))
        #expect(quiet == .unavailable(.tooLittle))
        var empty = request()
        empty.snapshot = ActivitySnapshot(period: .day(Fixtures.today))
        #expect(await service.open(empty) == .unavailable(.noData))
        #expect(await store.deckHistory() == DeckHistory())
        #expect(await store.recaps().isEmpty)
    }

    @Test func anImpossibleDayIsNotFinalUntilConfirmed() async {
        let asked = await service.open(request(metres: 160_000, day: Fixtures.yesterday))
        guard case .needsConfirmation(let recap, let metres) = asked else {
            Issue.record("expected a question, got \(asked)")
            return
        }
        #expect(metres == 160_000)
        #expect(!recap.isFinal && recap.card(.forComparison) == nil)
        let confirmed = await service.open(request(metres: 160_000, day: Fixtures.yesterday, confirmed: true))
        #expect(confirmed.recap?.isFinal == true)
    }

    @Test func callsAtTheSameTimeDrawOneCard() async {
        let request = request()
        let service = service
        await withTaskGroup(of: Void.self) { group in
            for _ in 0..<8 { group.addTask { _ = await service.open(request) } }
        }
        let shown = await store.deckHistory().shown.filter { $0.card == .forComparison }
        #expect(shown.count == 1)
    }

    @Test func backgroundRefreshNeverDraws() async {
        let recap = await service.open(request()).recap
        let history = await store.deckHistory()
        if let recap {
            _ = service.refreshedMainResult(of: recap, metres: 5250)
            #expect(service.refreshedMainResult(of: recap, metres: 1) == nil)
        }
        #expect(await store.deckHistory() == history)
    }

    @Test func seeingTheSameCardTwiceIsOneEntry() async {
        guard let recap = await service.open(request(.week)).recap,
            let first = CollectionLogic.entry(for: .forComparison, in: recap),
            let again = CollectionLogic.entry(for: .forComparison, in: recap)
        else {
            Issue.record("no week recap")
            return
        }
        #expect(first.id == again.id)
        #expect(first.window == .week && first.day == recap.period.first)
        #expect(CollectionLogic.lastDay(of: first) == recap.period.last)
        #expect(CollectionLogic.entry(for: .share, in: recap) == nil)
    }
}
