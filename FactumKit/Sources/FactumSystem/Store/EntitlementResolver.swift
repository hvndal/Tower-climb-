import FactumCore
import Foundation

/// What is needed from one StoreKit transaction.
public struct SubscriptionRecord: Hashable, Sendable {
    public var productID: String
    public var expiresAt: Date?
    public var revokedAt: Date?
    /// Replaced by a higher plan in the same group.
    public var isUpgraded: Bool
    public var isTrial: Bool
    /// Renewal state is "in grace period".
    public var isInGracePeriod: Bool

    public init(
        productID: String, expiresAt: Date? = nil, revokedAt: Date? = nil, isUpgraded: Bool = false,
        isTrial: Bool = false, isInGracePeriod: Bool = false
    ) {
        self.productID = productID
        self.expiresAt = expiresAt
        self.revokedAt = revokedAt
        self.isUpgraded = isUpgraded
        self.isTrial = isTrial
        self.isInGracePeriod = isInGracePeriod
    }
}

public enum EntitlementResolver {
    /// The best live subscription among `records`, or `.free`.
    public static func resolve(_ records: [SubscriptionRecord], now: Date) -> Entitlement {
        let live = records.compactMap { record -> Entitlement? in
            guard record.revokedAt == nil, !record.isUpgraded, let plan = ProPlan(productID: record.productID) else { return nil }
            let entitlement = Entitlement(
                plan: plan, expiresAt: record.expiresAt, isTrial: record.isTrial, isInGracePeriod: record.isInGracePeriod)
            return entitlement.isPro(at: now) ? entitlement : nil
        }
        return live.max { ($0.expiresAt ?? .distantFuture) < ($1.expiresAt ?? .distantFuture) } ?? .free
    }
}
