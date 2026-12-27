import Testing

@testable import FactumCore

@Suite struct AweTests {
    @Test func theLineFitsTheSize() {
        #expect(Awe.tier(Verdict(kind: .times, count: 10), metres: 5000) == .huge)
        #expect(Awe.tier(Verdict(kind: .times, count: 1), metres: 5000) == .done)
        #expect(Awe.tier(Verdict(kind: .almost, count: 10), metres: 5000) == .near)
        #expect(Awe.tier(Verdict(kind: .times, count: 3), metres: 30) == .tiny)
        #expect(Awe.tier(.none, metres: 5000) == nil)
    }

    @Test func theSameResultKeepsItsLine() {
        let verdict = Verdict(kind: .times, count: 1)
        let first = Awe.key(verdict, metres: 900, itemID: "a", day: 12)
        #expect(first == Awe.key(verdict, metres: 900, itemID: "a", day: 12))
        #expect(first?.hasPrefix("awe.done.") == true)
        #expect(first != Awe.key(verdict, metres: 900, itemID: "a", day: 13))
    }
}
