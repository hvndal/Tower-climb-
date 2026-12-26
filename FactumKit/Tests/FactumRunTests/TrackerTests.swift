import FactumCore
import Foundation
import Testing

@testable import FactumRun

@Suite struct TrackerTests {
    private func running(_ chain: [ChainLink] = Fixture.demoChain, usesGPS: Bool = true) -> RunTracker {
        var tracker = RunTracker(chain: chain, usesGPS: usesGPS)
        _ = tracker.start(at: Fixture.start)
        return tracker
    }

    /// The brief's table: countdown from 2.44 km, one Golden Gate hit at 2.74 km, then York.
    @Test func goldenGateCountdownHitAndWhatComesNext() {
        var tracker = running(usesGPS: false)
        _ = tracker.add(Fixture.step(2430, at: 870))
        _ = tracker.tick(at: Fixture.start.addingTimeInterval(875))
        #expect(tracker.state.next?.featID == "golden_gate_length")
        #expect(tracker.state.display == .cruising)

        let entered = tracker.add(Fixture.step(2440, at: 880))
        #expect(entered.countdownIDs == ["golden_gate_length"])
        #expect(tracker.state.display == .soClose(featID: "golden_gate_length", remainingMetres: 297))

        #expect(tracker.add(Fixture.step(2736, at: 980)).hitIDs.isEmpty)
        let hit = tracker.add(Fixture.step(2740, at: 985))
        #expect(hit.hitIDs == ["golden_gate_length"])
        #expect(tracker.state.display == .hit(featID: "golden_gate_length"))
        #expect(tracker.state.next?.featID == "york_city_walls")
        #expect(tracker.state.remainingMetres == 660)

        #expect(tracker.add(Fixture.step(2800, at: 988)).hitIDs.isEmpty)
        #expect(tracker.state.display == .hit(featID: "golden_gate_length"))
        _ = tracker.tick(at: Fixture.start.addingTimeInterval(989))
        #expect(tracker.state.display == .cruising)
        #expect(tracker.state.hits.count == 3)
    }

    @Test func aHitNeedsEveryMetre() {
        var tracker = running([ChainLink(featID: "a", metres: 1000)], usesGPS: false)
        #expect(tracker.add(Fixture.step(999.999, at: 300)).hitIDs.isEmpty)
        #expect(tracker.add(Fixture.step(1000, at: 301)).hitIDs == ["a"])
        #expect(tracker.add(Fixture.step(1400, at: 400)).isEmpty)
        #expect(tracker.state.display == .cruising)
        #expect(tracker.state.progressToNext == 1)
    }

    @Test func theProgressLineFillsFromTheLastHit() {
        var tracker = running(usesGPS: false)
        _ = tracker.add(Fixture.step(503, at: 100))
        #expect(tracker.state.progressToNext == 0.5)
        _ = tracker.add(Fixture.step(1458, at: 400))
        #expect(tracker.state.progressToNext == 0.5)
    }

    @Test func pausingFreezesTheCountdownAndTheTime() {
        var tracker = running()
        _ = tracker.feed(Fixture.straight(1...300))
        let metres = tracker.state.metres
        let display = tracker.state.display
        #expect(display == .soClose(featID: "apollo11_whole_walk", remainingMetres: 1006 - metres))

        #expect(tracker.pause(at: Fixture.start.addingTimeInterval(300)) == [.paused])
        #expect(tracker.feed(Fixture.straight(301...900)).isEmpty)
        _ = tracker.add(Fixture.step(3000, at: 900))
        _ = tracker.tick(at: Fixture.start.addingTimeInterval(1000))
        #expect(tracker.state.metres == metres)
        #expect(tracker.state.display == display)
        #expect(tracker.state.elapsed == 300)
        #expect(tracker.state.phase == .paused)

        #expect(tracker.resume(at: Fixture.start.addingTimeInterval(1000)) == [.resumed])
        _ = tracker.add(Fixture.sample(north: 5000, at: 1001))
        #expect(tracker.state.metres == metres, "Ground moved while paused is not counted")
        for second in 1002...1010 {
            _ = tracker.add(Fixture.sample(north: 5000 + Double(second - 1001) * 2.8, at: Double(second)))
        }
        #expect(tracker.state.metres > metres + 20)
        #expect(tracker.state.metres < metres + 26)
        #expect(tracker.state.elapsed == 310)
    }

    @Test func pausedStepsAreNotCounted() {
        var tracker = running(usesGPS: false)
        _ = tracker.add(Fixture.step(500, at: 180))
        _ = tracker.pause(at: Fixture.start.addingTimeInterval(180))
        _ = tracker.add(Fixture.step(700, at: 200))
        _ = tracker.resume(at: Fixture.start.addingTimeInterval(240))
        _ = tracker.add(Fixture.step(750, at: 260))
        #expect(tracker.state.metres == 550)

        _ = tracker.pause(at: Fixture.start.addingTimeInterval(260))
        _ = tracker.resume(at: Fixture.start.addingTimeInterval(500))
        _ = tracker.add(Fixture.step(1200, at: 502))
        #expect(tracker.state.metres == 550, "No sample arrived during the pause, so the first only resets the base")
        _ = tracker.add(Fixture.step(1230, at: 505))
        #expect(tracker.state.metres == 580)
    }

    @Test func standingStillIsNotMovingTime() {
        var tracker = running()
        _ = tracker.feed(Fixture.straight(1...100))
        for second in 101...400 {
            _ = tracker.add(Fixture.sample(north: 280, at: Double(second), speed: 0))
        }
        #expect(tracker.isStationary)
        #expect(tracker.state.elapsed < 115)
        #expect(tracker.state.metres <= 280.5)
        _ = tracker.tick(at: Fixture.start.addingTimeInterval(500))
        #expect(tracker.state.elapsed < 115)
        for second in 501...520 {
            _ = tracker.add(Fixture.sample(north: 280 + Double(second - 500) * 2.8, at: Double(second)))
        }
        #expect(!tracker.isStationary)
        #expect(tracker.state.elapsed > 125)
    }

    @Test func stepsDoNotAddToGoodGPS() {
        var tracker = running()
        for second in 1...200 {
            _ = tracker.add(Fixture.sample(north: Double(second) * 2.8, at: Double(second)))
            if second % 3 == 0 { _ = tracker.add(Fixture.step(Double(second) * 3, at: Double(second))) }
        }
        #expect(tracker.source == .gps)
        #expect(tracker.state.metres <= 560.5)
        #expect(tracker.state.metres > 550)
    }

    @Test func stepsTakeOverWhenGPSGoesQuietAndHandBack() {
        var tracker = running()
        _ = tracker.feed(Fixture.straight(1...100))
        for second in stride(from: 102, through: 130, by: 2) {
            _ = tracker.add(Fixture.step(Double(second) * 2.8, at: Double(second)))
        }
        #expect(tracker.source == .gps, "Thirty seconds of silence are allowed first")
        for second in stride(from: 132, through: 200, by: 2) {
            _ = tracker.add(Fixture.step(Double(second) * 2.8, at: Double(second)))
        }
        #expect(tracker.source == .steps)
        #expect(!tracker.state.usesGPS)
        let underground = tracker.state.metres
        #expect(abs(underground - 560) < 12, "\(underground)")

        _ = tracker.add(Fixture.sample(north: 205 * 2.8, at: 205))
        #expect(tracker.source == .gps)
        #expect(tracker.state.metres == underground, "The gap the steps covered is not counted again")
        for second in 206...300 {
            _ = tracker.add(Fixture.sample(north: Double(second) * 2.8, at: Double(second)))
        }
        let afterwards = tracker.state.metres - underground
        #expect(afterwards <= 95 * 2.8 + 0.5)
        #expect(afterwards > 95 * 2.8 - 8)
    }

    @Test func preciseLocationOffFallsBackToStepsAtOnce() {
        var tracker = running()
        _ = tracker.add(Fixture.sample(north: 0, at: 1, accuracy: 3000, reduced: true))
        #expect(tracker.isPreciseLocationOff)
        _ = tracker.add(Fixture.step(1100, at: 2))
        #expect(tracker.source == .steps)
        #expect(tracker.state.metres == 1100)
        #expect(tracker.state.hits.map(\.featID) == ["apollo11_whole_walk"])
        #expect(tracker.state.hits.first?.location == nil)
    }

    @Test func withoutGPSTheChainStillWorksAndThereIsNoRoute() {
        var tracker = running(usesGPS: false)
        #expect(tracker.add(Fixture.sample(north: 5000, at: 5)).isEmpty)
        for second in stride(from: 10, through: 1910, by: 10) {
            _ = tracker.add(Fixture.step(Double(second) * 2.8, at: Double(second)))
        }
        let record = tracker.end(at: Fixture.start.addingTimeInterval(1910)).record
        #expect(record?.hits.map(\.featID) == Fixture.fiveDemoFeats)
        #expect(record?.route.isEmpty == true)
        #expect(record.map { RunSummary(record: $0).pins.isEmpty } == true)
    }

    @Test func aChosenFeatCloserThanThreeHundredMetresCountsDownFromTheStart() {
        var tracker = RunTracker(chain: [ChainLink(featID: "a", metres: 200)], targetFeatID: "a")
        let events = tracker.start(at: Fixture.start)
        #expect(events.countdownIDs == ["a"])
        #expect(tracker.state.display == .soClose(featID: "a", remainingMetres: 200))
        #expect(tracker.state.targetFeatID == "a")
    }

    @Test func callsOutOfOrderDoNothing() {
        var tracker = RunTracker(chain: Fixture.demoChain)
        #expect(tracker.add(Fixture.sample(north: 0, at: 0)).isEmpty)
        #expect(tracker.pause(at: Fixture.start).isEmpty)
        #expect(tracker.end(at: Fixture.start).isEmpty)
        _ = tracker.start(at: Fixture.start)
        #expect(tracker.start(at: Fixture.start).isEmpty)
        #expect(tracker.resume(at: Fixture.start).isEmpty)
        #expect(tracker.end(at: Fixture.start.addingTimeInterval(5)).record != nil)
        #expect(tracker.end(at: Fixture.start.addingTimeInterval(6)).isEmpty)
        #expect(tracker.add(Fixture.step(5000, at: 7)).isEmpty)
        #expect(tracker.state.metres == 0)
    }

    @Test func aSavedRunCarriesOnWithoutRepeatingOrDoubleCounting() throws {
        var tracker = running(usesGPS: false)
        _ = tracker.add(Fixture.step(1700, at: 600))
        let data = try JSONEncoder().encode(tracker.state)
        var restored = RunTracker(restoring: try JSONDecoder().decode(RunState.self, from: data), usesGPS: false)
        #expect(restored.state.id == tracker.state.id)
        #expect(restored.state.display == .soClose(featID: "champs_elysees_length", remainingMetres: 210))
        // The restarted step source reports the total since the start of the run.
        #expect(restored.add(Fixture.step(1750, at: 620)).isEmpty)
        #expect(restored.state.metres == 1700)
        let events = restored.add(Fixture.step(1970, at: 700))
        #expect(events.hitIDs == ["champs_elysees_length"])
        #expect(events.countdownIDs.isEmpty)
        #expect(restored.state.metres == 1920)
    }

    @Test func theSummarySaysWhatWasHitAndPinsIt() {
        var tracker = running()
        _ = tracker.feed(Fixture.straight(1...720))
        let record = tracker.end(at: Fixture.start.addingTimeInterval(720)).record
        let summary = record.map(RunSummary.init(record:))
        #expect(summary?.featCount == 2)
        #expect(summary?.pins.map(\.featID) == ["apollo11_whole_walk", "champs_elysees_length"])
        #expect(summary?.pins.map(\.isLast) == [false, true])
        let north = (summary?.pins.last?.location.latitude ?? 0) * Fixture.metresPerDegree
        #expect(abs(north - 1910) < 10)
        #expect((summary?.route.count ?? 0) > 100)
    }
}
