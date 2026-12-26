import FactumCore
import Foundation

/// One time the app asked StoreKit for a rating. StoreKit does not say whether it showed anything.
public struct ReviewPrompt: Hashable, Sendable, Codable {
    /// The app version that asked.
    public var version: String
    public var day: DayStamp
    /// The win count at that moment.
    public var wins: Int

    public init(version: String, day: DayStamp, wins: Int) {
        self.version = version
        self.day = day
        self.wins = wins
    }
}

/// Wins so far and every time a rating was asked for.
public struct ReviewHistory: Hashable, Sendable, Codable {
    public var wins: Int
    /// The latest wins by id, so that opening the same recap again does not count twice.
    public var countedWins: [String]
    /// Oldest first.
    public var prompts: [ReviewPrompt]

    public init(wins: Int = 0, countedWins: [String] = [], prompts: [ReviewPrompt] = []) {
        self.wins = wins
        self.countedWins = countedWins
        self.prompts = prompts
    }

    /// False when this win was already counted.
    public mutating func recordWin(_ id: String) -> Bool {
        guard !countedWins.contains(id) else { return false }
        wins += 1
        countedWins.append(id)
        if countedWins.count > 50 { countedWins.removeFirst(countedWins.count - 50) }
        return true
    }

    public mutating func recordPrompt(version: String, day: DayStamp) {
        prompts.append(ReviewPrompt(version: version, day: day, wins: wins))
    }
}

/// The circumstances at the moment a rating could be asked for.
public struct ReviewContext: Hashable, Sendable {
    /// Demo or test launch arguments are on.
    public var isSuppressed: Bool
    public var onboardingDone: Bool
    /// The made up example day is on screen.
    public var isExample: Bool
    /// A run is going on, or its summary is still on screen.
    public var isRunning: Bool
    public var secondsSinceLaunch: TimeInterval
    /// Nil when there was no win since the app started.
    public var secondsSinceWin: TimeInterval?
    /// Since the paywall (or a purchase sheet) was last on screen; zero while it still is. Nil when
    /// it has not been shown since the app started.
    public var secondsSincePaywall: TimeInterval?

    public init(
        isSuppressed: Bool = false, onboardingDone: Bool = true, isExample: Bool = false, isRunning: Bool = false,
        secondsSinceLaunch: TimeInterval, secondsSinceWin: TimeInterval?, secondsSincePaywall: TimeInterval? = nil
    ) {
        self.isSuppressed = isSuppressed
        self.onboardingDone = onboardingDone
        self.isExample = isExample
        self.isRunning = isRunning
        self.secondsSinceLaunch = secondsSinceLaunch
        self.secondsSinceWin = secondsSinceWin
        self.secondsSincePaywall = secondsSincePaywall
    }
}

/// When to ask for a rating: right after a real win, at most once per app version, and less and less
/// often. StoreKit has its own limit on top (three times in 365 days).
public struct ReviewPolicy: Sendable {
    /// Wins before the first ask.
    public static let firstAskWins = 3
    /// A finished run of at least this length is a win even without a feat.
    public static let winningRunMetres = 1000.0
    /// A win is stale after this long.
    public static let winWindow: TimeInterval = 180
    public static let launchQuiet: TimeInterval = 20
    public static let paywallQuiet: TimeInterval = 600

    public init() {}

    /// Every `-factum.` launch argument is for demos and tests, and none of those may ask.
    public static func isSuppressed(arguments: [String]) -> Bool {
        arguments.contains { $0.hasPrefix("-factum.") }
    }

    public static func isWinningRun(metres: Double, featCount: Int) -> Bool {
        featCount > 0 || metres >= winningRunMetres
    }

    /// Days that must have passed since the last of `askCount` asks: 60, 120, 240, then 365.
    public static func requiredDays(after askCount: Int) -> Int {
        min(60 << min(max(askCount - 1, 0), 4), 365)
    }

    /// Wins that must have been added since the last of `askCount` asks: 5, 10, 20, then 40.
    public static func requiredWins(after askCount: Int) -> Int {
        min(5 << min(max(askCount - 1, 0), 4), 40)
    }

    public func shouldAsk(_ history: ReviewHistory, version: String, day: DayStamp, context: ReviewContext) -> Bool {
        guard !context.isSuppressed, context.onboardingDone, !context.isExample, !context.isRunning,
            context.secondsSinceLaunch >= Self.launchQuiet,
            let sinceWin = context.secondsSinceWin, sinceWin >= 0, sinceWin <= Self.winWindow,
            context.secondsSincePaywall.map({ $0 >= Self.paywallQuiet }) ?? true,
            !version.isEmpty, !history.prompts.contains(where: { $0.version == version })
        else { return false }
        guard let last = history.prompts.last else { return history.wins >= Self.firstAskWins }
        let asked = history.prompts.count
        return day.dayNumber - last.day.dayNumber >= Self.requiredDays(after: asked)
            && history.wins - last.wins >= Self.requiredWins(after: asked)
    }
}

/// Factum's page on the App Store.
public enum AppStoreListing {
    /// The numeric Apple ID from App Store Connect. Empty until the app has one, which hides the
    /// "Rate Factum" row.
    public static let appStoreID = ""

    /// Opens the App Store on the "write a review" sheet. Nil without a valid ID.
    public static func writeReviewURL(appStoreID: String = appStoreID) -> URL? {
        guard !appStoreID.isEmpty, appStoreID.allSatisfy({ $0.isASCII && $0.isNumber }) else { return nil }
        return URL(string: "https://apps.apple.com/app/id\(appStoreID)?action=write-review")
    }
}
