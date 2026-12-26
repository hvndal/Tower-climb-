import FactumCore
import FactumRun
import Foundation
import Testing

@testable import FactumSystem

@Suite struct LocalStateReviewTests {
    @Test func stateSavedBeforeRatingsStillLoads() throws {
        let old = #"{"confirmedRecapIDs":["a"],"timeZones":[],"revealedKey":"k"}"#
        let state = try JSONDecoder().decode(LocalState.self, from: Data(old.utf8))
        #expect(state.revealedKey == "k")
        #expect(state.review == nil)
    }

    @Test func theRatingHistoryIsKept() throws {
        var history = ReviewHistory()
        _ = history.recordWin("run:1")
        history.recordPrompt(version: "1.0.0", day: DayStamp(iso: "2026-12-22")!)
        let data = try JSONEncoder().encode(LocalState(review: history))
        #expect(try JSONDecoder().decode(LocalState.self, from: data).review == history)
    }
}
