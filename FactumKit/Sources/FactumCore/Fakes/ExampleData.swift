import Foundation

/// The labelled example day and week: used by "Not now" in onboarding, previews, tests and `-factum.demo`.
public enum ExampleData {
    /// Tuesday 22 December 2026, the day used by the design images.
    public static let today = DayStamp(year: 2026, month: 12, day: 22)

    public static func daySnapshot(on day: DayStamp = today) -> ActivitySnapshot {
        let hourly: [Int: Double] = [7: 450, 8: 600, 10: 250, 12: 700, 13: 350, 16: 400, 18: 2000, 20: 450]
        return ActivitySnapshot(
            period: .day(day),
            walkingRunningMetres: 5200,
            steps: 6840,
            flightsClimbed: 16,
            hours: hourly.sorted { $0.key < $1.key }.map { HourBucket(hour: $0.key, metres: $0.value, steps: Int($0.value * 1.3)) },
            days: [DayTotals(day: day, walkingRunningMetres: 5200, steps: 6840, flightsClimbed: 16)]
        )
    }

    /// 38.4 km and 76 flights, best day Saturday.
    public static func weekSnapshot(containing day: DayStamp = today, calendar: CalendarContext = CalendarContext()) -> ActivitySnapshot {
        let period = ActivityPeriod.week(containing: day, calendar: calendar)
        let metres: [Double] = [4200, 5200, 3900, 4800, 5100, 9800, 5400]
        let flights = [8, 16, 9, 10, 7, 18, 8]
        let days = period.days.enumerated().map { index, stamp in
            DayTotals(day: stamp, walkingRunningMetres: metres[index % 7], steps: Int(metres[index % 7] * 1.3), flightsClimbed: flights[index % 7])
        }
        return ActivitySnapshot(
            period: period,
            walkingRunningMetres: days.reduce(0) { $0 + $1.walkingRunningMetres },
            steps: days.reduce(0) { $0 + $1.steps },
            flightsClimbed: days.reduce(0) { $0 + $1.flightsClimbed },
            hours: [HourBucket(hour: 8, metres: 8000), HourBucket(hour: 12, metres: 9400), HourBucket(hour: 18, metres: 21_000)],
            days: days
        )
    }

    public static let colosseumLap = Comparison(
        id: "colosseum_lap", place: "Colosseum", subject: "Once round the outside", deck: .places, core: true,
        metric: .distance, value: Length(landmarkMetres: 545), minimum: Length(landmarkMetres: 524),
        maximum: Length(landmarkMetres: 547), truth: .disputed,
        lines: [
            .exact: "You circled the Colosseum.", .almost: "You almost circled the Colosseum.",
            .multiple: "You circled the Colosseum {n} times.",
            .almostMultiple: "You almost circled the Colosseum {n} times.",
            .more: "You circled the Colosseum, and then some.",
            .moreMultiple: "You circled the Colosseum more than {n} times.",
        ],
        regions: ["IT"], vivid: 3, photoID: "colosseum-from-above"
    )

    public static let colosseumHeight = Comparison(
        id: "colosseum_height", place: "Colosseum", subject: "Height", deck: .places, core: true,
        metric: .climb, value: Length(landmarkMetres: 48.5), minimum: Length(landmarkMetres: 48),
        maximum: Length(landmarkMetres: 50), truth: .disputed,
        lines: [
            .exact: "You climbed the height of the Colosseum.", .almost: "You almost climbed the height of the Colosseum.",
            .multiple: "You climbed the height of the Colosseum {n} times.",
            .about: "You climbed about the height of the Colosseum.",
        ],
        regions: ["IT"], vivid: 3
    )

    /// The finished example "Your day", so the demo needs no engine.
    public static func dayRecap(on day: DayStamp = today) -> Recap {
        let snapshot = daySnapshot(on: day)
        let number = NumberSummary(metres: snapshot.walkingRunningMetres, steps: snapshot.steps, flights: snapshot.flightsClimbed)
        let lap = ComparisonResult(comparison: colosseumLap, verdict: Verdict(kind: .almost, count: 10), covered: LengthRange(personMetres: 5200))
        let height = ComparisonResult(comparison: colosseumHeight, verdict: Verdict(kind: .about, count: 1), covered: LengthRange(flights: 16))
        return Recap(
            type: .day,
            period: .day(day),
            cards: [
                RecapCard(kind: .yourNumber, payload: .number(number)),
                RecapCard(kind: .forComparison, payload: .comparison(lap)),
                RecapCard(kind: .detail, payload: .busiestHour(hour: 18, metres: 2000, share: 2000.0 / 5200.0)),
                RecapCard(kind: .twist, payload: .comparison(height)),
                RecapCard(kind: .share, payload: .share(lap)),
            ],
            number: number,
            isFinal: false,
            generatedAt: day.startDate(timeZone: .gmt).addingTimeInterval(19 * 3600),
            contentVersion: 0
        )
    }

    /// The demo run chain from the brief.
    public static let chainFeats: [Feat] = [
        Feat(id: "apollo11_whole_walk", value: 1006, kind: "space", photoID: nil),
        Feat(id: "champs_elysees_length", value: 1910, kind: "places", regions: ["FR"]),
        Feat(id: "golden_gate_length", value: 2737, kind: "places", regions: ["US"], photoID: "feat-golden-gate"),
        Feat(id: "york_city_walls", value: 3400, kind: "places", regions: ["GB"]),
        Feat(id: "zoo_elephant_day", value: 5300, kind: "creatures"),
        Feat(id: "corinth_canal", value: 6343, kind: "places", regions: ["GR"]),
    ]
}

/// A catalogue made of the example rows.
public struct ExampleCatalog: ContentCatalog {
    public var version: Int { 0 }
    public var comparisons: [Comparison] { [ExampleData.colosseumLap, ExampleData.colosseumHeight] }
    public var feats: [Feat] { ExampleData.chainFeats }
    public init() {}
}
