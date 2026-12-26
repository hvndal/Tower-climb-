import FactumCore
import Foundation

/// One plan as the paywall shows it. Prices come from the store; percentages are worked out from
/// them and are never typed in.
public struct ProOffer: Identifiable, Hashable, Sendable {
    public var plan: ProPlan
    /// The full amount charged, formatted by the store. The most prominent price on the paywall.
    public var displayPrice: String
    public var price: Decimal
    /// `price` divided by the months of the plan, formatted in the store's currency.
    public var monthlyDisplayPrice: String
    /// "44% less than monthly". Nil for the monthly plan and when monthly is not available.
    public var savingPercent: Int?
    /// Days of the free trial this person can have. Nil when there is none for them.
    public var trialDays: Int?
    public var id: String { plan.productID }

    public init(plan: ProPlan, displayPrice: String, price: Decimal, monthlyDisplayPrice: String, savingPercent: Int? = nil, trialDays: Int? = nil) {
        self.plan = plan
        self.displayPrice = displayPrice
        self.price = price
        self.monthlyDisplayPrice = monthlyDisplayPrice
        self.savingPercent = savingPercent
        self.trialDays = trialDays
    }
}

extension ProPlan {
    public var months: Int {
        switch self {
        case .monthly: 1
        case .sixMonths: 6
        case .yearly: 12
        }
    }
}

public enum PaywallPricing {
    /// How much less a month of `plan` costs than the monthly plan, in whole percent, rounded down
    /// so it is never overstated. Nil when it saves nothing.
    public static func savingPercent(price: Decimal, plan: ProPlan, monthlyPrice: Decimal?) -> Int? {
        guard plan != .monthly, let monthlyPrice, monthlyPrice > 0, price > 0 else { return nil }
        let full = monthlyPrice * Decimal(plan.months)
        var percent = (full - price) / full * 100
        var rounded = Decimal()
        NSDecimalRound(&rounded, &percent, 0, .down)
        let value = NSDecimalNumber(decimal: rounded).intValue
        return value > 0 ? value : nil
    }

    /// The offers in the order monthly, six months, yearly, with savings filled in.
    public static func offers(_ offers: [ProOffer]) -> [ProOffer] {
        let monthly = offers.first { $0.plan == .monthly }?.price
        return offers
            .map { offer in
                var offer = offer
                offer.savingPercent = savingPercent(price: offer.price, plan: offer.plan, monthlyPrice: monthly)
                return offer
            }
            .sorted { $0.plan.months < $1.plan.months }
    }

    /// The US prices of `Config/Factum.storekit`, for demo mode and previews.
    public static var demoOffers: [ProOffer] {
        offers([
            ProOffer(plan: .monthly, displayPrice: "$5.99", price: Decimal(string: "5.99") ?? 0, monthlyDisplayPrice: "$5.99"),
            ProOffer(plan: .sixMonths, displayPrice: "$19.99", price: Decimal(string: "19.99") ?? 0, monthlyDisplayPrice: "$3.33"),
            ProOffer(plan: .yearly, displayPrice: "$29.99", price: Decimal(string: "29.99") ?? 0, monthlyDisplayPrice: "$2.50", trialDays: 7),
        ])
    }
}

public enum PurchaseOutcome: Hashable, Sendable {
    case success
    /// Waiting for someone else, such as Ask to Buy. It arrives later by itself.
    case pending
    case cancelled
    case failed
}

/// Demo mode: a "purchase" is remembered until the app quits.
public actor DemoEntitlementSource: EntitlementSource {
    private var value: Entitlement

    public init(_ value: Entitlement = .free) {
        self.value = value
    }

    public func set(_ value: Entitlement) { self.value = value }
    public func current() -> Entitlement { value }
    /// The app model applies a demo purchase itself, so there is nothing to listen to.
    public func changes() -> AsyncStream<Entitlement> { AsyncStream { $0.finish() } }
}
