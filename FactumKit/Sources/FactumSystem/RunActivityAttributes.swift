#if os(iOS)
import ActivityKit
import Foundation

/// The Live Activity for Go: distance, time and the countdown to the next feat. No route or location.
public struct RunActivityAttributes: ActivityAttributes {
    public struct ContentState: Codable, Hashable, Sendable {
        public var metres: Double
        /// Start of the moving timer (now minus moving time), for `Text(timerInterval:)`.
        public var timerStart: Date
        /// Set while paused: the frozen moving time.
        public var pausedElapsed: TimeInterval?
        public var nextFeatID: String?
        public var remainingMetres: Double?
        public var isSoClose: Bool
        public var hitCount: Int

        public init(metres: Double, timerStart: Date, pausedElapsed: TimeInterval? = nil, nextFeatID: String? = nil, remainingMetres: Double? = nil, isSoClose: Bool = false, hitCount: Int = 0) {
            self.metres = metres
            self.timerStart = timerStart
            self.pausedElapsed = pausedElapsed
            self.nextFeatID = nextFeatID
            self.remainingMetres = remainingMetres
            self.isSoClose = isSoClose
            self.hitCount = hitCount
        }
    }

    public var isWalk: Bool

    public init(isWalk: Bool) {
        self.isWalk = isWalk
    }
}
#endif
