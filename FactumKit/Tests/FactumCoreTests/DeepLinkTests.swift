import Foundation
import Testing

@testable import FactumCore

@Suite struct DeepLinkTests {
    private func parse(_ string: String) -> DeepLink? { URL(string: string).flatMap { DeepLink($0) } }

    @Test func routes() {
        #expect(parse("factum://today") == .today)
        #expect(parse("factum://go") == .go)
        #expect(parse("factum://collection") == .collection)
        #expect(parse("factum://pro") == .pro)
        #expect(parse("factum://recap") == .recap(.day))
    }

    @Test func recapPeriods() {
        #expect(parse("factum://recap/day") == .recap(.day))
        #expect(parse("factum://recap/week") == .recap(.week))
        #expect(parse("factum://recap?period=month") == .recap(.month))
        #expect(parse("factum://recap/decade") == .recap(.day))
    }

    @Test func toleratesCaseSlashesAndCampaigns() {
        #expect(parse("FACTUM://Today/") == .today)
        #expect(parse("factum:today") == .today)
        #expect(parse("factum:///collection") == .collection)
        #expect(parse("factum://pro?ct=summer&ppid=abc") == .pro)
    }

    @Test func rejectsEverythingElse() {
        #expect(parse("factum://") == nil)
        #expect(parse("factum://settings") == nil)
        #expect(parse("https://today") == nil)
        #expect(parse("other://go") == nil)
    }
}
