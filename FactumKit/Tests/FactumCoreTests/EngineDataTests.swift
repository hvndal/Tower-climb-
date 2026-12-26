import Foundation
import Testing

@testable import FactumCore

private let evaluator = ComparisonEvaluator()

private func covered(_ input: String, climb: Bool) -> LengthRange {
    climb ? LengthRange(flights: Int(input)!) : LengthRange(personMetres: Double(input)!)
}

@Suite struct EngineComparisonCSVTests {
    @Test func everyRowOfComparisonTests() throws {
        let rows = try BriefData.rows("comparison-tests.csv")
        #expect(rows.count == 75)
        for row in rows {
            let id = row["comparison_id"]!
            let comparison = try #require(BriefData.byID[id])
            let value = covered(row["input"]!, climb: row["unit"] == "flights")
            let verdict = evaluator.verdict(for: comparison, covered: value)
            let label = "\(id) \(row["input"]!) \(row["unit"]!)"
            #expect(verdict.kind == VerdictKind(testLabel: row["verdict"]!), "\(label)")
            #expect(verdict.count == Int(row["count"]!), "\(label)")
            #expect((ComparisonText.english(comparison, verdict: verdict) ?? "") == row["english_sentence"]!, "\(label)")
        }
    }

    @Test func everyRowOfShuffleTests() throws {
        let rows = try BriefData.rows("shuffle-tests.csv")
        #expect(rows.count == 8)
        for row in rows {
            let bag = BagCard.shuffledBag(installSeed: UInt64(row["seed"]!)!, recapType: .day, bagNumber: Int(row["bag"]!)!)
            #expect(bag.map(\.description).joined(separator: " ") == row["order"]!)
        }
    }

    @Test func weekAndMonthBagsUseTheirOwnSeeds() {
        #expect(
            BagCard.shuffledBag(installSeed: 7, recapType: .week, bagNumber: 1)
                == BagCard.shuffledBag(installSeed: 7 + 1_000_000, recapType: .day, bagNumber: 1))
        #expect(
            BagCard.shuffledBag(installSeed: 7, recapType: .month, bagNumber: 1)
                == BagCard.shuffledBag(installSeed: 7 + 2_000_000, recapType: .day, bagNumber: 1))
    }

    @Test func everyRowOfSelectionTests() throws {
        let rows = try BriefData.rows("selection-tests.csv")
        #expect(rows.count == 10)
        let deck = SurpriseDeck()
        for row in rows {
            let slot: ComparisonSlot =
                switch row["card"]! {
                case "comparison": .comparison
                case "twist": .twist
                case "climb": .climb
                default: .oddOne
                }
            let metric = ComparisonMetric(rawValue: row["metric"]!)!
            let type: RecapType = row["window"] == "week" ? .week : .day
            let seed = UInt64(row["seed"]!)!
            let number = Int(row["day_or_week_number"]!)!
            var main: ComparisonResult?
            var mainRow: Comparison?
            if let id = row["not_near"], !id.isEmpty {
                mainRow = BriefData.byID[id]
            } else if let place = row["place_of_comparison_card"], !place.isEmpty {
                mainRow = BriefData.comparisons.first { $0.place == place && $0.metric != .climb }
            }
            if let mainRow {
                main = ComparisonResult(comparison: mainRow, verdict: Verdict(kind: .times, count: 1), covered: LengthRange(exact: mainRow.value))
            }
            let value = covered(row["value"]!, climb: metric == .climb)
            let request = DealRequest(
                slot: slot, recapType: type, metric: metric, covered: value, day: DayStamp(dayNumber: number),
                periodNumber: number, installSeed: seed, region: row["region"], dailyMetres: metric == .climb ? 0 : value.least.metres,
                mainCard: main)

            var history = DeckHistory()
            if slot == .comparison {
                // A single card: a bag holding only the card named in the row.
                let card = try #require(BagCard(name: row["deck"]!))
                history.states[type] = DeckState(seed: seed, remaining: [card])
            }
            let result = deck.deal(request, from: BriefData.comparisons, history: &history)
            let label = "\(row["card"]!) \(row["expected_id"]!)"
            #expect(result?.comparisonID == row["expected_id"], "\(label)")
            #expect(result?.verdict.kind == VerdictKind(testLabel: row["verdict"]!), "\(label)")
            #expect(result?.verdict.count == Int(row["count"]!), "\(label)")
        }
    }

    @Test func everyRowOfDeckTests() throws {
        let rows = try BriefData.rows("deck-tests.csv")
        #expect(rows.count == 265)
        let deck = SurpriseDeck()
        var runs: [String: DeckHistory] = [:]
        var failures: [String] = []
        for row in rows {
            let run = [row["run"]!, row["region"]!, row["seed"]!].joined(separator: " ")
            let type: RecapType = row["window"] == "week" ? .week : .day
            let number = Int(row["day_or_week_number"]!)!
            let seed = UInt64(row["seed"]!)!
            let wheelchair = row["wheelchair"] == "yes"
            let metres = Double(row["metres"]!)!
            let flights = Int(row["flights"]!) ?? 0
            let metric: ComparisonMetric = wheelchair ? .wheelchairDistance : .distance
            var history = runs[run] ?? DeckHistory()
            func request(_ slot: ComparisonSlot, _ metric: ComparisonMetric, _ covered: LengthRange, _ main: ComparisonResult?) -> DealRequest {
                DealRequest(
                    slot: slot, recapType: type, metric: metric, covered: covered, day: DayStamp(dayNumber: number),
                    periodNumber: number, installSeed: seed, region: row["region"], usesWheelchair: wheelchair,
                    dailyMetres: metres, mainCard: main)
            }
            let distance = LengthRange(personMetres: metres)
            let main = deck.outcome(request(.comparison, metric, distance, nil), from: BriefData.comparisons, history: &history)
            var climbID = ""
            if flights > 0, !wheelchair {
                let slot: ComparisonSlot = type == .day ? .twist : .climb
                climbID = deck.deal(request(slot, .climb, LengthRange(flights: flights), main?.result), from: BriefData.comparisons, history: &history)?.comparisonID ?? ""
            }
            var oddID = ""
            if type == .week {
                oddID = deck.deal(request(.oddOne, metric, distance, main?.result), from: BriefData.comparisons, history: &history)?.comparisonID ?? ""
            }
            runs[run] = history

            let comparison = main.flatMap { BriefData.byID[$0.result.comparisonID] }
            let drawn = main.map { $0.usedFallback ? "fallback" : $0.bagCard!.description } ?? ""
            let sentence = comparison.flatMap { c in main.flatMap { ComparisonText.english(c, verdict: $0.result.verdict) } } ?? ""
            let mainID: String = main?.result.comparisonID ?? ""
            let mainLabel: String = main.map { label($0.result.verdict) } ?? "none"
            let count: String = String(main?.result.verdict.count ?? 0)
            let got: [String] = [drawn, mainID, mainLabel, count, climbID, oddID, sentence]
            let columns: [String] = ["drawn_deck", "card_2", "verdict", "count", "climb_card", "odd_card", "card_2_sentence"]
            let want: [String] = columns.map { row[$0]! }
            if got != want { failures.append("\(run) #\(number): got \(got) want \(want)") }
        }
        #expect(runs.count == 8)
        #expect(failures.isEmpty, "\(failures.count) rows differ, first: \(failures.prefix(6).joined(separator: "\n"))")
    }

    private func label(_ verdict: Verdict) -> String {
        switch verdict.kind {
        case .almost: "almost N"
        case .times: "N times"
        case .moreThan: "more than N"
        case .about: "about"
        case .none: "none"
        }
    }
}
