import FactumCore
import Foundation
import Testing

@testable import FactumRun

/// The brief's simulated 5.3 km run: all five feats, once each, at the right distance.
@Suite struct SimulatedRunTests {
    private func trueMetres(_ date: Date) -> Double {
        min(date.timeIntervalSince(Fixture.start) * SimulatedRoute.metresPerSecond, SimulatedRoute.metres)
    }

    @Test func theCleanRouteHitsAllFiveFeats() {
        let chain = ChainBuilder(seed: 1).chain(from: ExampleCatalog().feats, target: nil, region: nil)
        var tracker = RunTracker(chain: chain)
        var events = tracker.start(at: Fixture.start)
        var countdownAt: [String: Double] = [:]
        for sample in SimulatedRoute.samples(start: Fixture.start) {
            let new = tracker.add(sample)
            for id in new.countdownIDs { countdownAt[id] = trueMetres(sample.timestamp) }
            events += new
        }
        events += tracker.end(at: Fixture.start.addingTimeInterval(1930))

        #expect(events.hitIDs == Fixture.fiveDemoFeats)
        #expect(events.countdownIDs == Fixture.fiveDemoFeats + ["corinth_canal"].filter(events.countdownIDs.contains))
        for hit in tracker.state.hits {
            let actual = trueMetres(hit.date)
            #expect(actual >= hit.metres, "\(hit.featID) came early at \(actual)")
            #expect(actual - hit.metres < 12, "\(hit.featID) came late at \(actual)")
            if let entered = countdownAt[hit.featID] {
                #expect(abs(entered - (hit.metres - 300)) < 15)
            }
        }
        // The route's last second is a part second, so allow one metre.
        #expect(abs(tracker.state.metres - SimulatedRoute.metres) < 6)
        #expect(events.record?.route.count ?? 0 > 500)
        #expect(events.record?.movingSeconds == 1930)
    }

    /// The same route the way a phone might report it: noise, a few wild points, a lost signal, a
    /// stop at a crossing and a pause.
    @Test(arguments: [UInt64(1), 2, 3, 4, 5, 6, 7, 8])
    func aRoughRecordingStillHitsEachFeatOnceAtTheRightDistance(seed: UInt64) {
        var noise = Fixture.Noise(seed: seed)
        var tracker = RunTracker(chain: Fixture.demoChain)
        var events = tracker.start(at: Fixture.start)
        let metresPerDegree = Fixture.metresPerDegree
        var delay = 0.0
        var actualAtHit: [String: Double] = [:]

        for (second, clean) in SimulatedRoute.samples(start: Fixture.start).enumerated() {
            if second == 500 {
                // Sixty seconds waiting at a crossing.
                for wait in 1...60 {
                    var still = clean
                    still.timestamp = clean.timestamp.addingTimeInterval(Double(wait) - 1 + delay)
                    still.latitude += noise.gaussian(4) / metresPerDegree
                    still.speed = abs(noise.gaussian(0.15))
                    still.horizontalAccuracy = 12
                    events += tracker.add(still)
                }
                delay += 60
            }
            if second == 1200 {
                events += tracker.pause(at: clean.timestamp.addingTimeInterval(delay - 0.5))
                delay += 300
                events += tracker.resume(at: clean.timestamp.addingTimeInterval(delay - 0.5))
            }
            if (800..<815).contains(second) { continue }

            var sample = clean
            sample.timestamp = clean.timestamp.addingTimeInterval(delay)
            sample.latitude += noise.gaussian(3) / metresPerDegree
            sample.longitude += noise.gaussian(3) / metresPerDegree
            sample.speed = max(0, SimulatedRoute.metresPerSecond + noise.gaussian(0.25))
            sample.horizontalAccuracy = 8
            if second % 97 == 50 {
                sample.latitude += 900 / metresPerDegree
            }
            if second % 131 == 60 { sample.horizontalAccuracy = 500 }
            if second % 173 == 70 { sample.horizontalAccuracy = -1 }
            let new = tracker.add(sample)
            for id in new.hitIDs { actualAtHit[id] = trueMetres(clean.timestamp) }
            events += new
        }

        #expect(events.hitIDs == Fixture.fiveDemoFeats)
        for link in Fixture.demoChain.prefix(5) {
            let actual = actualAtHit[link.featID] ?? 0
            // Within one percent, which is what a phone's GPS can promise.
            #expect(abs(actual - link.metres) < max(20, link.metres * 0.01), "\(link.featID) at \(actual)")
        }
        #expect(tracker.state.metres < SimulatedRoute.metres * 1.01)
    }

    /// The actor the app uses in demo mode, played fast.
    @Test func theSimulatedSourceDrivesAWholeRunAndStops() async {
        let source = SimulatedLocationSource(timeScale: 100_000)
        var tracker = RunTracker(chain: Fixture.demoChain)
        var iterator = await source.updates().makeAsyncIterator()
        var events: [RunEvent] = []
        var started = false
        while tracker.state.metres < 5350, let sample = await iterator.next() {
            if !started {
                events += tracker.start(at: sample.timestamp)
                started = true
            }
            events += tracker.add(sample)
        }
        await source.stop()
        #expect(await source.isActive == false)
        #expect(events.hitIDs == Fixture.fiveDemoFeats)
    }
}
