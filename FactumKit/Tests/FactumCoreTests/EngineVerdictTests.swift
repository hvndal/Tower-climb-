import Foundation
import Testing

@testable import FactumCore

@Suite struct EnginePropertyTests {
    /// Over every row of comparisons.csv and a sweep around every multiple: "almost" never appears
    /// at or past the target, "N times" never below it, "more than N" only past it.
    @Test func wordingNeverOverstates() {
        let evaluator = ComparisonEvaluator()
        #expect(BriefData.comparisons.count > 200)
        let factors = [0.5, 0.85, 0.899, 0.9, 0.901, 0.95, 0.99, 0.999, 1.0, 1.001, 1.05, 1.051, 1.2, 1.49, 1.5, 1.51]
        var seen: Set<VerdictKind> = []
        var wrong: [String] = []
        for row in BriefData.comparisons {
            let counts = row.use == .multiples ? [2, 3, 7, 999, 1000, 50_000, 99_999, 100_000] : Array(1...13)
            for count in counts {
                for base in [row.minimum, row.value, row.maximum] {
                    for factor in factors {
                        let metres = base.metres * Double(count) * factor
                        var ranges = [LengthRange(personMetres: metres), LengthRange(exact: Length(millimetres: Int64(count) * base.millimetres))]
                        if row.metric == .climb, metres < 100_000 {
                            ranges.append(LengthRange(flights: Int(metres / 3.0)))
                        }
                        for covered in ranges {
                            let verdict = evaluator.verdict(for: row, covered: covered)
                            guard verdict.isTrue else { continue }
                            seen.insert(verdict.kind)
                            let n = Int64(verdict.count)
                            let ok: Bool =
                                switch verdict.kind {
                                case .almost: covered.most.millimetres < n * row.minimum.millimetres
                                case .times:
                                    // A band row's "you did it" means inside the published band.
                                    covered.least.millimetres >= n * (row.use == .band ? row.minimum : row.maximum).millimetres
                                case .moreThan: covered.least.millimetres > n * row.maximum.millimetres
                                case .about: covered.least.millimetres * 100 >= 95 * row.maximum.millimetres
                                case .none: true
                                }
                            if !ok || row.lines[verdict.lineForm!] == nil { wrong.append("\(row.id) \(covered) \(verdict)") }
                        }
                    }
                }
            }
        }
        #expect(wrong.isEmpty, "\(wrong.prefix(5))")
        #expect(seen == [.almost, .times, .moreThan, .about])
    }

    @Test func exactlyTheTargetIsNeverAlmost() {
        for row in BriefData.comparisons {
            let verdict = ComparisonEvaluator().verdict(for: row, covered: LengthRange(exact: row.maximum))
            #expect(!(verdict.kind == .almost && verdict.count == 1), "\(row.id)")
        }
    }
}

@Suite struct EnginePhrasingTests {
    private func fill(_ pattern: String, _ count: Int, _ language: String, times: Bool = true) -> String {
        ComparisonText.fill(
            pattern: pattern, count: count, shownCount: count, countsTimes: times, language: language,
            locale: Locale(identifier: language))
    }

    @Test func english() {
        #expect(fill("You did it %2$@.", 2, "en") == "You did it twice.")
        #expect(fill("You did it %2$@.", 10, "en-GB") == "You did it ten times.")
        #expect(fill("That's %2$@ whales.", 2, "en", times: false) == "That's two whales.")
        #expect(fill("You did it %2$@.", 1200, "en") == "You did it 1,200 times.")
        #expect(fill("%2$@: 100%%.", 3, "en") == "three times: 100%.")
        #expect(fill("%1$lld, %2$@.", 3, "en") == "3, three times.")
    }

    @Test func german() {
        #expect(fill("%2$@mal um das Kolosseum.", 2, "de") == "zweimal um das Kolosseum.")
        #expect(fill("%2$@mal um das Kolosseum.", 10, "de") == "zehnmal um das Kolosseum.")
        #expect(fill("%2$@mal um das Kolosseum.", 13, "de") == "13-mal um das Kolosseum.")
        #expect(fill("Das sind %2$@ Wale.", 13, "de") == "Das sind 13 Wale.")
    }

    @Test func japaneseUsesDigits() {
        #expect(fill("コロッセオ%2$@周分。", 3, "ja") == "コロッセオ3周分。")
    }

    @Test func korean() {
        #expect(fill("콜로세움 %2$@바퀴.", 2, "ko") == "콜로세움 두 바퀴.")
        #expect(fill("콜로세움 %2$@번.", 10, "ko") == "콜로세움 열 번.")
        #expect(fill("콜로세움 %2$@바퀴.", 11, "ko") == "콜로세움 11바퀴.")
    }

    @Test func chinese() {
        #expect(fill("繞了羅馬競技場%2$@圈。", 2, "zh-Hant") == "繞了羅馬競技場兩圈。")
        #expect(fill("绕了罗马斗兽场%2$@圈。", 2, "zh-Hans") == "绕了罗马斗兽场两圈。")
        #expect(fill("繞了羅馬競技場%2$@圈。", 15, "zh-Hant") == "繞了羅馬競技場 15 圈。")
    }

    @Test func portuguese() {
        #expect(fill("%2$@ vezes.", 2, "pt-BR") == "duas vezes.")
        #expect(fill("São %2$@ baleias.", 2, "pt-PT") == "São duas baleias.")
        #expect(fill("São %2$@ elefantes.", 2, "pt-BR") == "São dois elefantes.")
        #expect(fill("São %2$@ dias.", 2, "pt-BR") == "São dois dias.")
    }

    @Test func otherLanguagesAndFallback() {
        #expect(fill("%2$@ fois.", 3, "fr-CA") == "trois fois.")
        #expect(fill("%2$@ veces.", 25, "es-MX") == "25 veces.")
        #expect(fill("%2$@ बार", 3, "hi").hasSuffix(" बार"))
    }

    @Test func aboutRoundsBigCountsForDisplayOnly() throws {
        let pizza = try #require(BriefData.comparisons.first { $0.use == .multiples && $0.lines[.multiple]?.lowercased().contains("about {n}") == true })
        #expect(ComparisonText.displayedCount(14_857, comparison: pizza, form: .multiple) == 15_000)
        #expect(ComparisonText.displayedCount(999, comparison: pizza, form: .multiple) == 999)
    }

    @Test func variationMovesEveryPeriod() {
        let days = (0..<30).map { LineVariation.index(installSeed: .max, periodNumber: $0, salt: 1, count: 8) }
        #expect(Set(days).count == 8)
        #expect(zip(days, days.dropFirst()).allSatisfy { $0 != $1 || $0 == 0 })
        #expect(LineVariation.index(installSeed: 3, periodNumber: 4, salt: 0, count: 1) == 0)
    }

    @Test func sentenceFallsBackToTheEnglishSource() throws {
        let colosseum = try #require(BriefData.byID["colosseum_lap"])
        let result = ComparisonResult(comparison: colosseum, verdict: Verdict(kind: .almost, count: 10), covered: LengthRange(personMetres: 5200))
        #expect(ComparisonText.sentence(for: result, comparison: colosseum) == "You almost circled the Colosseum ten times.")
        #expect(ComparisonText.sentence(for: result, comparison: colosseum, voice: .me) == nil)
    }
}

@Suite struct EngineFeatMatchingTests {
    private func feat(_ id: String, _ value: Double, _ unit: FeatUnit = .metres, metric: ComparisonMetric = .distance, kind: String = "a", regions: [String] = []) -> Feat {
        Feat(
            id: id, metric: metric, value: value, unit: unit, windows: [.year], kind: kind, truth: .recorded,
            source: "", regions: regions, photoID: nil)
    }

    private let year = ActivityPeriod.year(containing: DayStamp(iso: "2026-07-01")!)
    private let today = DayStamp(iso: "2026-12-31")!

    private func snapshot(_ metres: Double, flights: Int = 0) -> ActivitySnapshot {
        ActivitySnapshot(period: year, walkingRunningMetres: metres, flightsClimbed: flights)
    }

    @Test func closestReachedFeatFromNinetyEightPercent() {
        let feats = [feat("small", 100_000), feat("near", 990_000), feat("far", 1_200_000), feat("almost", 1_010_000)]
        let matcher = FeatMatcher()
        #expect(matcher.match(snapshot(1_000_000), feats: feats, collection: [], today: today, region: nil)?.id == "near")
        #expect(matcher.verdict(for: feats[3], in: snapshot(1_000_000)).kind == .almost)
        #expect(matcher.verdict(for: feats[2], in: snapshot(1_000_000)) == .none)
        #expect(matcher.verdict(for: feats[1], in: snapshot(1_000_000)).kind == .times)
        #expect(matcher.match(snapshot(0), feats: feats, collection: [], today: today, region: nil) == nil)
    }

    @Test func noRepeatWithinSixtyDaysWhileAGoodAlternativeExists() {
        let feats = [feat("best", 990_000), feat("second", 900_000), feat("tiny", 1000)]
        let recent = [CollectionEntry(itemID: "best", day: today.adding(days: -10), window: .year, metres: 1_000_000)]
        let matcher = FeatMatcher()
        #expect(matcher.match(snapshot(1_000_000), feats: feats, collection: recent, today: today, region: nil)?.id == "second")
        let old = [CollectionEntry(itemID: "best", day: today.adding(days: -61), window: .year, metres: 1_000_000)]
        #expect(matcher.match(snapshot(1_000_000), feats: feats, collection: old, today: today, region: nil)?.id == "best")
        // Only a tiny feat left: repeating the good one is better.
        #expect(matcher.match(snapshot(1_000_000), feats: [feats[0], feats[2]], collection: recent, today: today, region: nil)?.id == "best")
    }

    @Test func localFeatsAndFlights() {
        let matcher = FeatMatcher()
        let feats = [feat("world", 995_000), feat("local", 985_000, regions: ["DE"])]
        #expect(matcher.match(snapshot(1_000_000), feats: feats, collection: [], today: today, region: "DE")?.id == "local")
        let flights = [feat("stairs", 100, .flights, metric: .climb), feat("height", 330, metric: .climb)]
        #expect(matcher.match(snapshot(1000, flights: 108), feats: flights, collection: [], today: today, region: nil) != nil)
    }
}
