import Foundation

/// Taut and quiet: nothing bounces. Durations in seconds.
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
    /// The settling time of the two springs and of the quick fade.
    public static let snappyDuration = 0.28
    public static let smoothDuration = 0.45
    public static let fadeDuration = 0.15
    /// How far a full-width button dips under the finger.
    public static let pressScale = 0.97
    /// Smaller controls and cards dip a little further, or it would not be seen.
    public static let smallPressScale = 0.96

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

#if os(iOS) || os(watchOS)
import SwiftUI

extension Motion {
    /// Presses, toggles and whatever else answers a finger. A spring takes over mid-flight.
    public static var snappy: Animation { .spring(duration: snappyDuration, bounce: 0) }
    /// Content arriving and screens changing.
    public static var smooth: Animation { .spring(duration: smoothDuration, bounce: 0) }
    /// A state swapped in place, such as a label for its loader.
    public static var fade: Animation { .easeOut(duration: fadeDuration) }
    /// What stands in for movement with Reduce Motion.
    public static var reduced: Animation { .linear(duration: reducedFade) }
}
#endif
