import FactumCore
import Testing

@testable import FactumRun

@Suite struct RunContractTests {
    @Test func nextAndRemainingFollowHits() {
        var state = RunState(chain: [ChainLink(featID: "a", metres: 1000), ChainLink(featID: "b", metres: 1900)])
        state.metres = 760
        #expect(state.next?.featID == "a")
        #expect(state.remainingMetres == 240)
        state.hits = [RunHit(featID: "a", metres: 1000, elapsed: 360, date: .init(timeIntervalSinceReferenceDate: 360))]
        state.metres = 1000
        #expect(state.next?.featID == "b")
    }
}
