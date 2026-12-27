import Foundation

/// Calm, slow, never bouncy. Durations in seconds.
public enum Motion {
    public static let itemDuration = 0.38
    public static let itemStagger = 0.05
    public static let itemRise = 16.0
    /// Reduce Motion replaces every movement with a plain fade of this length.
    public static let reducedFade = 0.2
    public static let revealDuration = 1.8
    public static let countUpDuration = 0.75
    /// A big number turning up from zero like a dial, slow enough to watch.
    public static let dialDuration = 2.2
    public static let raceDuration = 1.8
    public static let headlineHold = 0.5
    public static let cardMinimumDuration = 4.0

    /// Delay before the item at `index` of a staggered group starts.
    public static func delay(forItem index: Int) -> Double {
        Double(max(0, index)) * itemStagger
    }

    public static func easeOut(_ t: Double, power: Double = 3) -> Double {
        let x = min(max(t, 0), 1)
        return 1 - pow(1 - x, power)
    }
}

/// The "almost" gesture: the light races, slows near the end and stops at the true fraction.
/// It is held for a moment, then the headline lands. A reached target closes with one flash.
public struct AlmostGesture: Hashable, Sendable {
    public enum Phase: Hashable, Sendable { case racing, holding, landed }

    /// True fraction of the target. Values of 1 or more mean the target was reached.
    public var target: Double
    public var raceDuration: Double
    public var hold: Double

    public init(target: Double, raceDuration: Double = Motion.raceDuration, hold: Double = Motion.headlineHold) {
        self.target = max(0, target)
        self.raceDuration = max(0, raceDuration)
        self.hold = max(0, hold)
    }

    public var reached: Bool { target >= 1 }
    public var landingTime: Double { raceDuration + hold }

    public func phase(at time: Double) -> Phase {
        if time < raceDuration { return .racing }
        return time < landingTime ? .holding : .landed
    }

    /// Drawn progress at `time`, as a share of `target` (0...1). Monotonic, never overshoots.
    public func drawn(at time: Double) -> Double {
        guard raceDuration > 0 else { return 1 }
        return Motion.easeOut(time / raceDuration, power: 3.4)
    }
}
