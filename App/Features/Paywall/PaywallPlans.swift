import FactumCore
import FactumSystem
import Foundation

/// What the paywall says about the store's offers. Pure: no views, no StoreKit, no typed-in prices.
struct PaywallPlans: Equatable {
    struct Row: Identifiable, Equatable {
        var offer: ProOffer
        /// The yearly plan, and only while it really is the cheapest per month.
        var isBestValue: Bool
        var id: ProPlan { offer.plan }
    }

    /// Longest plan first.
    var rows: [Row]

    init(offers: [ProOffer]) {
        let sorted = offers.sorted { $0.plan.months > $1.plan.months }
        rows = sorted.map { offer in
            let monthly = offer.price / Decimal(offer.plan.months)
            let cheapest = sorted.allSatisfy { other in
                other.plan == offer.plan || other.price / Decimal(other.plan.months) > monthly
            }
            return Row(offer: offer, isBestValue: offer.plan == .yearly && cheapest && sorted.count > 1)
        }
    }

    /// Yearly is preselected. Without it, the longest plan the store returned.
    var preselected: ProPlan? {
        rows.first { $0.offer.plan == .yearly }?.offer.plan ?? rows.first?.offer.plan
    }

    func offer(_ plan: ProPlan?) -> ProOffer? { rows.first { $0.offer.plan == plan }?.offer }

    /// The full amount charged and how often: the most prominent price.
    static func priceText(_ offer: ProOffer) -> TextKey {
        let price = TextKey.Argument.string(offer.displayPrice)
        return switch offer.plan {
        case .monthly: TextKey("paywall.price.monthly", [price])
        case .sixMonths: TextKey("paywall.price.sixmonths", [price])
        case .yearly: TextKey("paywall.price.yearly", [price])
        }
    }

    /// Trial length, renewal and price in one whole sentence, for the plan about to be bought.
    static func termsText(_ offer: ProOffer) -> TextKey {
        let price = TextKey.Argument.string(offer.displayPrice)
        if let days = offer.trialDays, days > 0 {
            return switch offer.plan {
            case .monthly: TextKey("paywall.terms.monthly.trial", [.int(days), price])
            case .sixMonths: TextKey("paywall.terms.sixmonths.trial", [.int(days), price])
            case .yearly: TextKey("paywall.terms.yearly.trial", [.int(days), price])
            }
        }
        return switch offer.plan {
        case .monthly: TextKey("paywall.terms.monthly", [price])
        case .sixMonths: TextKey("paywall.terms.sixmonths", [price])
        case .yearly: TextKey("paywall.terms.yearly", [price])
        }
    }

    /// "58%" in the person's own way of writing percentages, from the live prices.
    static func percent(_ whole: Int, locale: Locale = .current) -> String {
        (Double(whole) / 100).formatted(.percent.precision(.fractionLength(0)).locale(locale))
    }
}
