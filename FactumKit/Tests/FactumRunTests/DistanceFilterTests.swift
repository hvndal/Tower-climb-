import FactumCore
import Foundation
import Testing

@testable import FactumRun

@Suite struct DistanceFilterTests {
    private func total(_ filter: inout GPSDistanceFilter, _ samples: [LocationSample]) -> Double {
        samples.reduce(0) { $0 + filter.add($1) }
    }

    @Test func steadyRunningIsMeasuredWithoutOvercounting() {
        var filter = GPSDistanceFilter()
        let metres = total(&filter, Fixture.straight(0...1000))
        #expect(metres <= 2800.5)
        #expect(metres > 2790)
    }

    @Test(arguments: [-1.0, 51, 400, Double.nan])
    func badAccuracyIsDropped(accuracy: Double) {
        var filter = GPSDistanceFilter()
        _ = filter.add(Fixture.sample(north: 0, at: 0))
        #expect(filter.add(Fixture.sample(north: 10, at: 1, accuracy: accuracy)) == 0)
        #expect(filter.lastRejection != nil)
        #expect(!filter.movedAnchor)
    }

    @Test func invalidCoordinatesAreDropped() {
        var filter = GPSDistanceFilter()
        var sample = Fixture.sample(north: 0, at: 0)
        sample.latitude = -180
        sample.longitude = -180
        #expect(filter.add(sample) == 0)
        #expect(filter.lastRejection == .invalid)
    }

    @Test func reducedAccuracyIsDropped() {
        var filter = GPSDistanceFilter()
        _ = filter.add(Fixture.sample(north: 0, at: 0))
        #expect(filter.add(Fixture.sample(north: 20, at: 5, reduced: true)) == 0)
        #expect(filter.lastRejection == .reducedAccuracy)
    }

    @Test func staleSamplesAreDropped() {
        var filter = GPSDistanceFilter(notBefore: Fixture.start)
        #expect(filter.add(Fixture.sample(north: 0, at: -60)) == 0)
        #expect(filter.lastRejection == .stale)
        _ = filter.add(Fixture.sample(north: 0, at: 0))
        _ = filter.add(Fixture.sample(north: 10, at: 4))
        #expect(filter.add(Fixture.sample(north: 500, at: 2)) == 0)
        #expect(filter.lastRejection == .stale)
        #expect(filter.add(Fixture.sample(north: 500, at: 4)) == 0)
        #expect(filter.lastRejection == .stale)
    }

    @Test func anImpossibleJumpIsDropped() {
        var filter = GPSDistanceFilter()
        var metres = total(&filter, Fixture.straight(0...100))
        metres += filter.add(Fixture.sample(north: 2000, at: 101))
        #expect(filter.lastRejection == .jump)
        metres += total(&filter, Fixture.straight(102...200))
        #expect(metres <= 560.5)
        #expect(metres > 550)
    }

    /// The first fix can be the wrong one. The filter must not stay stuck to it, and the jump back
    /// is never counted.
    @Test func aBadFirstFixIsAbandonedWithoutCountingTheJump() {
        var filter = GPSDistanceFilter()
        var metres = filter.add(Fixture.sample(north: 5000, at: 0))
        metres += total(&filter, Fixture.straight(1...100))
        #expect(metres < 281)
        #expect(metres > 260)
    }

    @Test func aSignalGapCountsTheStraightLine() {
        var filter = GPSDistanceFilter()
        var metres = total(&filter, Fixture.straight(0...100))
        metres += total(&filter, Fixture.straight(160...200))
        #expect(metres > 550)
        #expect(metres <= 560.5)
    }

    @Test func breakingTheSegmentCountsNothingAcrossIt() {
        var filter = GPSDistanceFilter()
        _ = total(&filter, Fixture.straight(0...10))
        filter.breakSegment()
        #expect(filter.add(Fixture.sample(north: 900, at: 600)) == 0)
    }

    @Test(arguments: [true, false])
    func standingStillAddsAlmostNothing(reportsSpeed: Bool) {
        var filter = GPSDistanceFilter()
        var noise = Fixture.Noise(seed: 7)
        var metres = 0.0
        for second in 0..<600 {
            metres += filter.add(Fixture.sample(
                north: noise.gaussian(6), east: noise.gaussian(6), at: Double(second), accuracy: 10,
                speed: reportsSpeed ? abs(noise.gaussian(0.2)) : nil
            ))
        }
        #expect(metres < 40, "\(metres) m in ten minutes of standing still")
        #expect(filter.isStationary)
    }

    /// Position noise alone must not lengthen a run, or hits would come early.
    @Test(arguments: [UInt64(1), 2, 3, 4, 5])
    func noiseDoesNotInflateDistance(seed: UInt64) {
        var filter = GPSDistanceFilter()
        var noise = Fixture.Noise(seed: seed)
        var metres = 0.0
        for second in 0...1000 {
            metres += filter.add(Fixture.sample(
                north: Double(second) * 2.8 + noise.gaussian(4), east: noise.gaussian(4), at: Double(second),
                accuracy: 8, speed: max(0, 2.8 + noise.gaussian(0.3))
            ))
        }
        #expect(metres < 2800 * 1.01, "\(metres)")
        #expect(metres > 2800 * 0.98, "\(metres)")
    }

    @Test(arguments: [UInt64(1), 2, 3, 4, 5])
    func withoutReportedSpeedNoiseStaysSmall(seed: UInt64) {
        var filter = GPSDistanceFilter()
        var noise = Fixture.Noise(seed: seed)
        var metres = 0.0
        for second in 0...1000 {
            metres += filter.add(Fixture.sample(
                north: Double(second) * 2.8 + noise.gaussian(3), east: noise.gaussian(3), at: Double(second),
                accuracy: 6, speed: nil
            ))
        }
        #expect(metres < 2800 * 1.01, "\(metres)")
        #expect(metres > 2800 * 0.96, "\(metres)")
    }

    @Test func aWanderingPointCannotAddMoreThanTheSpeedAllows() {
        var filter = GPSDistanceFilter()
        var metres = total(&filter, Fixture.straight(0...100, accuracy: 30))
        metres += filter.add(Fixture.sample(north: 101 * 2.8, east: 40, at: 101, accuracy: 30))
        metres += total(&filter, Fixture.straight(102...200, accuracy: 30))
        #expect(metres <= 560.5, "\(metres)")
        #expect(metres > 540)
    }

    @Test func aSpeedThatSaysStillIsNotBelievedForABigMove() {
        var filter = GPSDistanceFilter()
        var metres = 0.0
        for second in 0...200 {
            metres += filter.add(Fixture.sample(north: Double(second) * 2.8, at: Double(second), speed: 0))
        }
        #expect(metres > 480)
        #expect(metres <= 560.5)
    }
}
