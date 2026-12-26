import FactumCore
import Foundation
import Testing

@testable import FactumRun

@Suite struct ReviewPolicyTests {
    private let policy = ReviewPolicy()
    private let day = DayStamp(iso: "2026-12-22")!

    private var good: ReviewContext { ReviewContext(secondsSinceLaunch: 60, secondsSinceWin: 2) }

    private func history(wins: Int, prompts: [ReviewPrompt] = []) -> ReviewHistory {
        ReviewHistory(wins: wins, prompts: prompts)
    }

    @Test func firstAskNeedsThreeWins() {
        #expect(!policy.shouldAsk(history(wins: 2), version: "1.0.0", day: day, context: good))
        #expect(policy.shouldAsk(history(wins: 3), version: "1.0.0", day: day, context: good))
    }

    @Test func theSameWinCountsOnce() {
        var history = ReviewHistory()
        let first = history.recordWin("recap:a")
        let again = history.recordWin("recap:a")
        #expect(first && !again)
        #expect(history.wins == 1)
        for number in 0..<80 { _ = history.recordWin("run:\(number)") }
        #expect(history.wins == 81)
        #expect(history.countedWins.count == 50)
    }

    @Test func oncePerVersionWithGrowingSpacing() {
        let one = history(wins: 100, prompts: [ReviewPrompt(version: "1.0.0", day: day, wins: 3)])
        #expect(!policy.shouldAsk(one, version: "1.0.0", day: day.adding(days: 1000), context: good))
        #expect(!policy.shouldAsk(one, version: "1.1.0", day: day.adding(days: 59), context: good))
        #expect(policy.shouldAsk(one, version: "1.1.0", day: day.adding(days: 60), context: good))
        // The clock set back.
        #expect(!policy.shouldAsk(one, version: "1.1.0", day: day.adding(days: -5), context: good))

        var two = one
        two.recordPrompt(version: "1.1.0", day: day.adding(days: 60))
        #expect(two.prompts.last?.wins == 100)
        two.wins = 110
        #expect(!policy.shouldAsk(two, version: "1.2.0", day: day.adding(days: 60 + 119), context: good))
        #expect(policy.shouldAsk(two, version: "1.2.0", day: day.adding(days: 60 + 120), context: good))
        two.wins = 109
        #expect(!policy.shouldAsk(two, version: "1.2.0", day: day.adding(days: 500), context: good))
    }

    @Test func spacingIsCapped() {
        #expect((1...6).map(ReviewPolicy.requiredDays) == [60, 120, 240, 365, 365, 365])
        #expect((1...6).map(ReviewPolicy.requiredWins) == [5, 10, 20, 40, 40, 40])
    }

    @Test func badMomentsNeverAsk() {
        let ready = history(wins: 10)
        var bad: [ReviewContext] = []
        func change(_ edit: (inout ReviewContext) -> Void) {
            var context = good
            edit(&context)
            bad.append(context)
        }
        change { $0.isSuppressed = true }
        change { $0.onboardingDone = false }
        change { $0.isExample = true }
        change { $0.isRunning = true }
        change { $0.secondsSinceLaunch = 3 }
        change { $0.secondsSinceWin = nil }
        change { $0.secondsSinceWin = 181 }
        change { $0.secondsSincePaywall = 0 }
        change { $0.secondsSincePaywall = 599 }
        for context in bad {
            #expect(!policy.shouldAsk(ready, version: "1.0.0", day: day, context: context), "\(context)")
        }
        var later = good
        later.secondsSincePaywall = 600
        #expect(policy.shouldAsk(ready, version: "1.0.0", day: day, context: later))
    }

    @Test func demoAndTestArgumentsSuppress() {
        #expect(!ReviewPolicy.isSuppressed(arguments: ["/path/Factum", "-AppleLanguages", "(de)"]))
        for argument in ["-factum.demo", "-factum.simulatedRun", "-factum.skipOnboarding", "-factum.holdStories"] {
            #expect(ReviewPolicy.isSuppressed(arguments: ["Factum", argument]))
        }
    }

    @Test func winningRuns() {
        #expect(ReviewPolicy.isWinningRun(metres: 300, featCount: 1))
        #expect(ReviewPolicy.isWinningRun(metres: 1000, featCount: 0))
        #expect(!ReviewPolicy.isWinningRun(metres: 999, featCount: 0))
    }

    @Test func rateLinkNeedsAnID() {
        #expect(AppStoreListing.writeReviewURL(appStoreID: "") == nil)
        #expect(AppStoreListing.writeReviewURL(appStoreID: "abc") == nil)
        #expect(
            AppStoreListing.writeReviewURL(appStoreID: "123456789")?.absoluteString
                == "https://apps.apple.com/app/id123456789?action=write-review")
    }
}
