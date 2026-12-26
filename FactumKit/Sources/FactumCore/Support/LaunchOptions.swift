import Foundation

/// Launch arguments used by UI tests and for demos.
///
/// - `-factum.demo`: example day data, in memory store, no permissions asked.
/// - `-factum.simulatedRun`: GPS replaced by a simulated 5.36 km run.
/// - `-factum.timeScale N`: the simulated run plays N times faster (default 1).
/// - `-factum.skipOnboarding`, `-factum.reset`, `-factum.pro`
/// - `-factum.seed N`: install seed. `-factum.today YYYY-MM-DD`: the day treated as today.
public struct LaunchOptions: Hashable, Sendable {
    public var isDemo = false
    public var simulatedRun = false
    public var timeScale: Double = 1
    public var skipOnboarding = false
    public var reset = false
    public var forcePro = false
    public var seed: UInt64?
    public var today: DayStamp?

    public init() {}

    public init(arguments: [String]) {
        var iterator = arguments.makeIterator()
        while let argument = iterator.next() {
            switch argument {
            case "-factum.demo": isDemo = true
            case "-factum.simulatedRun": simulatedRun = true
            case "-factum.skipOnboarding": skipOnboarding = true
            case "-factum.reset": reset = true
            case "-factum.pro": forcePro = true
            case "-factum.timeScale":
                if let value = iterator.next().flatMap(Double.init), value > 0 { timeScale = value }
            case "-factum.seed": seed = iterator.next().flatMap { UInt64($0) }
            case "-factum.today": today = iterator.next().flatMap { DayStamp(iso: $0) }
            default: break
            }
        }
    }

    public static var current: LaunchOptions { LaunchOptions(arguments: ProcessInfo.processInfo.arguments) }
}
