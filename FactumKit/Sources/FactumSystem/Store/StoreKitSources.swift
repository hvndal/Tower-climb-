#if os(iOS) || os(watchOS)
import FactumCore
import Foundation
import StoreKit

/// What the person has paid for, read from StoreKit's current entitlements.
public actor StoreKitEntitlementSource: EntitlementSource {
    public init() {}

    public func current() async -> Entitlement {
        var records: [SubscriptionRecord] = []
        var groups: [String: [Product.SubscriptionInfo.Status]] = [:]
        // Holds subscriptions that are active or in a billing grace period.
        for await result in Transaction.currentEntitlements {
            guard case .verified(let transaction) = result, transaction.productType == .autoRenewable,
                ProPlan(productID: transaction.productID) != nil
            else { continue }
            var inGrace = false
            if let group = transaction.subscriptionGroupID {
                if groups[group] == nil {
                    groups[group] = (try? await Product.SubscriptionInfo.status(for: group)) ?? []
                }
                inGrace = (groups[group] ?? []).contains { status in
                    guard case .verified(let latest) = status.transaction else { return false }
                    return latest.productID == transaction.productID && status.state == .inGracePeriod
                }
            }
            records.append(
                SubscriptionRecord(
                    productID: transaction.productID, expiresAt: transaction.expirationDate,
                    revokedAt: transaction.revocationDate, isUpgraded: transaction.isUpgraded,
                    isTrial: transaction.offer?.paymentMode == .freeTrial, isInGracePeriod: inGrace))
        }
        return EntitlementResolver.resolve(records, now: Date())
    }

    /// The value now, then every change: purchases made elsewhere, renewals, refunds.
    public func changes() -> AsyncStream<Entitlement> {
        let (stream, continuation) = AsyncStream<Entitlement>.makeStream()
        let transactions = Task {
            continuation.yield(await self.current())
            for await result in Transaction.updates {
                if case .verified(let transaction) = result { await transaction.finish() }
                continuation.yield(await self.current())
            }
        }
        let statuses = Task {
            for await _ in Product.SubscriptionInfo.Status.updates {
                continuation.yield(await self.current())
            }
        }
        continuation.onTermination = { @Sendable _ in
            transactions.cancel()
            statuses.cancel()
        }
        return stream
    }
}

/// The three products, their offers and restoring. Buying itself starts in the view (iOS) or the
/// app model (watchOS), because it needs the screen.
public actor StoreKitProducts {
    private var products: [ProPlan: Product] = [:]

    public init() {}

    public func product(_ plan: ProPlan) async -> Product? {
        if products[plan] == nil { _ = await offers() }
        return products[plan]
    }

    /// Empty when the store cannot be reached.
    public func offers() async -> [ProOffer] {
        guard let loaded = try? await Product.products(for: ProPlan.allCases.map(\.productID)) else { return [] }
        var offers: [ProOffer] = []
        for product in loaded {
            guard let plan = ProPlan(productID: product.id) else { continue }
            products[plan] = product
            offers.append(
                ProOffer(
                    plan: plan, displayPrice: product.displayPrice, price: product.price,
                    monthlyDisplayPrice: (product.price / Decimal(plan.months)).formatted(product.priceFormatStyle),
                    trialDays: await trialDays(product)))
        }
        return PaywallPricing.offers(offers)
    }

    private func trialDays(_ product: Product) async -> Int? {
        guard let subscription = product.subscription, let offer = subscription.introductoryOffer,
            offer.paymentMode == .freeTrial, await subscription.isEligibleForIntroOffer
        else { return nil }
        let length = offer.period.value * offer.periodCount
        switch offer.period.unit {
        case .day: return length
        case .week: return length * 7
        case .month: return length * 30
        case .year: return length * 365
        @unknown default: return nil
        }
    }

    /// Finishes a verified purchase.
    public func complete(_ result: Product.PurchaseResult) async -> PurchaseOutcome {
        switch result {
        case .success(.verified(let transaction)):
            await transaction.finish()
            return .success
        case .success(.unverified): return .failed
        case .pending: return .pending
        case .userCancelled: return .cancelled
        @unknown default: return .failed
        }
    }

    /// Only from a "Restore Purchases" tap: it may ask the person to sign in.
    public func restore() async -> Bool {
        do {
            try await AppStore.sync()
            return true
        } catch {
            return false
        }
    }
}
#endif
