import FactumCore
import Foundation

/// Turns raw GPS samples into distance that can be trusted for a hit.
///
/// The rules, in order:
/// 1. Invalid, reduced accuracy, wildly inaccurate and stale samples are dropped.
/// 2. A sample that would need an impossible speed is dropped. If several in a row agree with each
///    other, the filter moves to them without counting the jump.
/// 3. While the reported speed says the person is standing still, nothing is counted.
/// 4. Distance is only counted once the position has really moved away from the last counted point,
///    and never more than the reported (Doppler) speed allows. Position noise therefore cannot
///    add distance on its own.
/// 5. Without a reported speed, positions are smoothed, need a larger move and are scaled down a
///    little, because it is better to count slightly short than to hit a feat early.
///
/// It never reads a clock: staleness is judged from sample timestamps and `notBefore`.
public struct GPSDistanceFilter: DistanceFiltering, Sendable {
    public struct Configuration: Hashable, Sendable {
        /// Metres. Samples with a larger uncertainty are dropped.
        public var maximumAccuracy: Double = 50
        /// Metres per second. Faster than a sprint means the point is wrong.
        public var maximumSpeed: Double = 12
        /// Metres per second. Slower than this is standing still.
        public var stationarySpeed: Double = 0.5
        /// How long standing still takes to count as stationary.
        public var stationaryAfter: TimeInterval = 10
        /// A longer silence than this is a signal gap: the straight line across it is counted.
        public var gapSeconds: TimeInterval = 5
        /// Samples this much older than `notBefore` are still accepted.
        public var startTolerance: TimeInterval = 5
        /// Consecutive agreeing "jumps" after which the filter moves to them.
        public var reanchorAfter: Int = 3
        /// Applied to distance measured from positions alone.
        public var speedlessScale: Double = 0.99

        public init() {}
    }

    public enum Rejection: Hashable, Sendable {
        case invalid, reducedAccuracy, inaccurate, stale, jump
    }

    public var configuration: Configuration
    /// Samples older than this (less the tolerance) are cached fixes from before the run or the pause.
    public var notBefore: Date?

    /// Why the last sample was dropped, or nil if it was used.
    public private(set) var lastRejection: Rejection?
    /// The last sample became a new counted point, so it belongs on the route.
    public private(set) var movedAnchor = false
    public private(set) var isStationary = false

    private struct Point: Hashable, Sendable {
        var latitude: Double
        var longitude: Double
    }

    private var newestTimestamp: Date?
    /// The last usable raw sample.
    private var previous: LocationSample?
    /// The last point distance was counted to.
    private var anchor: Point?
    private var lastMovement: Date?
    private var stillSince: Date?
    /// Metres the reported speed accounts for since `anchor`.
    private var speedBudget: Double = 0
    private var budgetIsComplete = true
    private var smoothed: Point?
    private var smoothedVariance: Double = 0
    private var outliers: [LocationSample] = []

    public init(configuration: Configuration = Configuration(), notBefore: Date? = nil) {
        self.configuration = configuration
        self.notBefore = notBefore
    }

    public mutating func breakSegment() {
        previous = nil
        anchor = nil
        smoothed = nil
        stillSince = nil
        lastMovement = nil
        speedBudget = 0
        budgetIsComplete = true
        outliers = []
        isStationary = false
        movedAnchor = false
    }

    public mutating func add(_ sample: LocationSample) -> Double {
        movedAnchor = false
        lastRejection = rejection(for: sample)
        guard lastRejection == nil else { return 0 }
        newestTimestamp = sample.timestamp

        guard let previous, anchor != nil else {
            restart(at: sample)
            return 0
        }

        let interval = sample.timestamp.timeIntervalSince(previous.timestamp)
        if isJump(from: previous, to: sample) {
            if let last = outliers.last, !isJump(from: last, to: sample) {
                outliers.append(sample)
            } else {
                outliers = [sample]
            }
            if outliers.count >= configuration.reanchorAfter {
                restart(at: sample)
            } else {
                lastRejection = .jump
            }
            return 0
        }
        outliers = []
        self.previous = sample
        smooth(sample, interval: interval)

        let speed = sample.speed.flatMap { $0.isFinite && $0 >= 0 ? $0 : nil }
        let raw = Point(latitude: sample.latitude, longitude: sample.longitude)
        let position = speed == nil ? (smoothed ?? raw) : raw
        guard let anchor else { return 0 }
        let moved = Self.metres(anchor, position)
        // A "standing still" speed that disagrees with a large move is not believed.
        let saysStill = speed.map { $0 < configuration.stationarySpeed } ?? false
        let speedIsWrong = saysStill && moved > max(30, 3 * sample.horizontalAccuracy)

        if saysStill, !speedIsWrong {
            let since = stillSince ?? previous.timestamp
            stillSince = since
            isStationary = sample.timestamp.timeIntervalSince(since) >= configuration.stationaryAfter
            return 0
        }
        stillSince = nil

        if let speed, !speedIsWrong, interval <= configuration.gapSeconds {
            speedBudget += speed * interval
        } else {
            budgetIsComplete = false
        }

        let threshold = speed == nil
            ? max(10, min(sample.horizontalAccuracy * 2.5, 40))
            : max(4, min(sample.horizontalAccuracy * 0.5, 15))
        guard moved >= threshold else {
            if speed == nil {
                let since = lastMovement ?? previous.timestamp
                isStationary = sample.timestamp.timeIntervalSince(since) >= configuration.stationaryAfter + 5
            } else {
                isStationary = false
            }
            return 0
        }

        let counted: Double
        if budgetIsComplete {
            counted = min(speedBudget, moved + sample.horizontalAccuracy)
        } else {
            counted = speed == nil ? moved * configuration.speedlessScale : moved
        }
        self.anchor = position
        speedBudget = 0
        budgetIsComplete = true
        lastMovement = sample.timestamp
        isStationary = false
        movedAnchor = true
        return counted
    }

    private func rejection(for sample: LocationSample) -> Rejection? {
        guard sample.latitude.isFinite, sample.longitude.isFinite, abs(sample.latitude) <= 90,
              abs(sample.longitude) <= 180, sample.horizontalAccuracy.isFinite, sample.horizontalAccuracy >= 0
        else { return .invalid }
        if sample.isReducedAccuracy { return .reducedAccuracy }
        if sample.horizontalAccuracy > configuration.maximumAccuracy { return .inaccurate }
        if let notBefore, sample.timestamp < notBefore.addingTimeInterval(-configuration.startTolerance) {
            return .stale
        }
        if let newestTimestamp, sample.timestamp <= newestTimestamp { return .stale }
        return nil
    }

    private mutating func restart(at sample: LocationSample) {
        breakSegment()
        previous = sample
        anchor = Point(latitude: sample.latitude, longitude: sample.longitude)
        smoothed = anchor
        smoothedVariance = sample.horizontalAccuracy * sample.horizontalAccuracy
        lastMovement = sample.timestamp
        movedAnchor = true
    }

    private func isJump(from: LocationSample, to: LocationSample) -> Bool {
        let distance = Self.metres(from.latitude, from.longitude, to.latitude, to.longitude)
        let allowance = max(from.horizontalAccuracy, to.horizontalAccuracy)
        let interval = max(1, to.timestamp.timeIntervalSince(from.timestamp))
        return (distance - allowance) / interval > configuration.maximumSpeed
    }

    /// A one dimensional Kalman filter per axis, used only when no speed is reported.
    private mutating func smooth(_ sample: LocationSample, interval: TimeInterval) {
        let measurement = max(1, sample.horizontalAccuracy * sample.horizontalAccuracy)
        guard var point = smoothed else {
            smoothed = Point(latitude: sample.latitude, longitude: sample.longitude)
            smoothedVariance = measurement
            return
        }
        // About 3 m/s of expected movement.
        let variance = smoothedVariance + 9 * interval * interval
        let gain = variance / (variance + measurement)
        point.latitude += gain * (sample.latitude - point.latitude)
        point.longitude += gain * (sample.longitude - point.longitude)
        smoothed = point
        smoothedVariance = (1 - gain) * variance
    }

    private static func metres(_ a: Point, _ b: Point) -> Double {
        metres(a.latitude, a.longitude, b.latitude, b.longitude)
    }

    /// Great circle distance on a sphere of the mean Earth radius.
    static func metres(_ latitude1: Double, _ longitude1: Double, _ latitude2: Double, _ longitude2: Double) -> Double {
        let radians = Double.pi / 180
        let phi1 = latitude1 * radians
        let phi2 = latitude2 * radians
        let dPhi = (latitude2 - latitude1) * radians
        let dLambda = (longitude2 - longitude1) * radians
        let a = sin(dPhi / 2) * sin(dPhi / 2) + cos(phi1) * cos(phi2) * sin(dLambda / 2) * sin(dLambda / 2)
        return 2 * 6_371_008.8 * asin(min(1, a.squareRoot()))
    }
}
