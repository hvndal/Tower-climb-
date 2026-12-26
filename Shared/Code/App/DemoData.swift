import FactumCore
import FactumSystem
import Foundation

/// What demo mode and the labelled example day start with, built from the real catalogue.
enum DemoData {
    /// The brief's run, used by demo mode and the simulated run.
    static let chainFeatIDs = [
        "apollo11_whole_walk", "champs_elysees_length", "golden_gate_length", "york_city_walls",
        "zoo_elephant_day", "corinth_canal",
    ]

    static func chain(from catalog: any ContentCatalog) -> [ChainLink] {
        chainFeatIDs.compactMap { id in
            catalog.feat(id: id)?.metres.map { ChainLink(featID: id, metres: $0) }
        }
    }

    /// Today's recap with the Colosseum already dealt, so the example tells the story of the design:
    /// 5.2 km is almost ten laps, 16 flights about its height.
    static func dayRecap(on day: DayStamp, catalog: any ContentCatalog) -> Recap? {
        let snapshot = ExampleData.daySnapshot(on: day)
        let evaluator = ComparisonEvaluator()
        func card(_ id: String, _ kind: RecapCardKind, _ covered: LengthRange) -> RecapCard? {
            guard let row = catalog.comparison(id: id) else { return nil }
            let verdict = evaluator.verdict(for: row, covered: covered)
            guard verdict.isTrue else { return nil }
            return RecapCard(kind: kind, payload: .comparison(ComparisonResult(comparison: row, verdict: verdict, covered: covered)))
        }
        let cards = [
            card("colosseum_lap", .forComparison, LengthRange(personMetres: snapshot.walkingRunningMetres)),
            card("colosseum_height", .twist, LengthRange(flights: snapshot.flightsClimbed)),
        ].compactMap { $0 }
        guard !cards.isEmpty else { return nil }
        return Recap(
            type: .day, period: .day(day), cards: cards,
            number: NumberSummary(metres: snapshot.walkingRunningMetres, steps: snapshot.steps, flights: snapshot.flightsClimbed),
            isFinal: false, generatedAt: day.startDate(timeZone: .gmt), contentVersion: catalog.version)
    }

    /// A little history, so Collection and the run summary are not empty in demo mode.
    static func seedHistory(into store: any FactumStore, today: DayStamp, catalog: any ContentCatalog) async {
        let past: [(id: String, daysAgo: Int, metres: Double)] = [
            ("golden_gate_length", 1, 2737), ("zoo_elephant_day", 3, 5300), ("marathon", 9, 42_195), ("colosseum_height", 45, 48.5),
        ]
        for item in past where catalog.comparison(id: item.id) != nil {
            let day = today.adding(days: -item.daysAgo)
            try? await store.add(
                CollectionEntry(
                    id: CollectionLogic.entryID(itemID: item.id, periodStart: day, window: .day),
                    itemID: item.id, day: day, window: .day, metres: item.metres))
        }
        let start = today.adding(days: -2).startDate(timeZone: .current).addingTimeInterval(8 * 3600)
        let samples = SimulatedRoute.samples(start: start)
        let hits = chain(from: catalog).filter { $0.metres <= SimulatedRoute.metres }.map { link in
            let sample = samples[min(samples.count - 1, Int(link.metres / SimulatedRoute.metresPerSecond))]
            return RunHit(
                featID: link.featID, metres: link.metres, elapsed: link.metres / SimulatedRoute.metresPerSecond,
                date: sample.timestamp, location: RoutePoint(latitude: sample.latitude, longitude: sample.longitude))
        }
        let seconds = SimulatedRoute.metres / SimulatedRoute.metresPerSecond
        try? await store.save(
            RunRecord(
                id: CollectionLogic.entryID(itemID: "demo-run", periodStart: today, window: .run), activity: .run,
                startedAt: start, endedAt: start.addingTimeInterval(seconds), movingSeconds: seconds,
                metres: SimulatedRoute.metres, hits: hits,
                route: stride(from: 0, to: samples.count, by: 5).map {
                    RoutePoint(latitude: samples[$0].latitude, longitude: samples[$0].longitude)
                }))
    }
}
