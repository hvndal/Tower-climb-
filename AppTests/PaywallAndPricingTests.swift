import FactumContent
import FactumCore
import FactumSystem
import Foundation
import Testing

@testable import Factum

struct PaywallPlansTests {
    @Test func yearlyIsPreselectedAndTheOnlyBestValue() {
        let plans = PaywallPlans(offers: PaywallPricing.demoOffers)
        #expect(plans.rows.map(\.offer.plan) == [.yearly, .sixMonths, .monthly])
        #expect(plans.preselected == .yearly)
        #expect(plans.rows.filter(\.isBestValue).map(\.offer.plan) == [.yearly])
    }

    @Test func noBestValueTagUnlessYearlyIsCheapestPerMonth() {
        var offers = PaywallPricing.demoOffers
        offers[2].price = 999
        #expect(PaywallPlans(offers: offers).rows.allSatisfy { !$0.isBestValue })
    }

    @Test func termsStateTrialAndPrice() throws {
        let plans = PaywallPlans(offers: PaywallPricing.demoOffers)
        let yearly = try #require(plans.offer(.yearly))
        #expect(PaywallPlans.termsText(yearly) == TextKey("paywall.terms.yearly.trial", [.int(7), .string("$29.99")]))
        let monthly = try #require(plans.offer(.monthly))
        #expect(PaywallPlans.termsText(monthly) == TextKey("paywall.terms.monthly", [.string("$5.99")]))
    }
}

struct CollectionShelfTests {
    /// Every kind the bundled content can produce has a place in the filter menu and a name.
    @Test func everyKindHasAName() throws {
        let catalog = try BundledCatalog.load()
        for kind in Set(catalog.feats.map(\.kind)).union(catalog.comparisons.map(\.deck.rawValue)) {
            #expect(CollectionShelf.kindOrder.contains(kind))
            let key = CollectionShelf.kindKey(kind)
            #expect(L10n.string(key) != key)
        }
    }

    @Test func aRunEntryIsAFeatAndADayEntryIsASentence() throws {
        let catalog = try BundledCatalog.load()
        let day = DayStamp(year: 2026, month: 12, day: 22)
        let entries = [PeriodKind.day, .run].map {
            CollectionEntry(itemID: "golden_gate_length", day: day, window: $0, metres: 2737)
        }
        let items = CollectionShelf.items(entries, recaps: [], catalog: catalog)
        #expect(items.count == 2)
        for item in items {
            switch item.words {
            case .featName: #expect(item.entry.window == .run)
            case .sentence(let result): #expect(item.entry.window == .day && result.verdict.isTrue)
            }
        }
    }
}

/// `PRICING.csv` is typed into App Store Connect by hand, so it is checked here.
struct PricingSheetTests {
    private func rows() throws -> [[String: String]] {
        let url = URL(filePath: #filePath)
            .deletingLastPathComponent().deletingLastPathComponent()
            .appending(path: "PRICING.csv")
        var lines = try String(contentsOf: url, encoding: .utf8)
            .split(separator: "\n").map { $0.split(separator: ",", omittingEmptySubsequences: false).map(String.init) }
        let header = lines.removeFirst()
        return lines.map { Dictionary(uniqueKeysWithValues: zip(header, $0)) }
    }

    @Test func everyStorefrontHasThreePricesThatKeepTheShape() throws {
        let rows = try rows()
        #expect(rows.count == 175)
        #expect(Set(rows.compactMap { $0["territory_code"] }).count == 175)
        for row in rows {
            let country = row["country_code"] ?? "?"
            let monthly = try #require(row["monthly"].flatMap(Double.init), "\(country)")
            let sixMonths = try #require(row["six_months"].flatMap(Double.init), "\(country)")
            let yearly = try #require(row["yearly"].flatMap(Double.init), "\(country)")
            #expect(sixMonths < 6 * monthly, "\(country)")
            // Clearly less than two six month plans.
            #expect(yearly <= 0.85 * 2 * sixMonths, "\(country)")
        }
    }

    @Test func theUnitedStatesPricesAreTheOnesInTheBrief() throws {
        let us = try #require(try rows().first { $0["country_code"] == "US" })
        #expect([us["monthly"], us["six_months"], us["yearly"]] == ["5.99", "19.99", "29.99"])
    }
}
