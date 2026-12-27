import Foundation

/// The three bars of `FactumLoader`.
enum LoaderPulse {
    static let period = 0.9

    /// 0...1 strength of bar `index` at `time`: a wave running from the first bar to the last.
    static func level(bar index: Int, at time: Double) -> Double {
        0.5 - 0.5 * cos((time / period - Double(index) * 0.18) * 2 * .pi)
    }
}

/// The shake of a failed action, by its `phase` from 0 to 1. At both ends the view is at rest.
enum Shake {
    static let duration = 0.36

    /// Sideways, as a share of the amplitude: three quick swings that die away.
    static func offset(at phase: Double) -> Double {
        let x = min(max(phase, 0), 1)
        return sin(x * 6 * .pi) * (1 - x)
    }

    /// The flash that stands in with Reduce Motion.
    static func opacity(at phase: Double) -> Double {
        1 - 0.6 * sin(min(max(phase, 0), 1) * .pi)
    }
}
