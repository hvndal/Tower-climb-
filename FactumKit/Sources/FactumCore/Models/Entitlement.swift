import Foundation

public enum ProPlan: String, Hashable, Sendable, Codable, CaseIterable {
    case monthly, sixMonths, yearly

    public var productID: String {
        switch self {
        case .monthly: "tech.mander.factum.pro.monthly"
        case .sixMonths: "tech.mander.factum.pro.sixmonths"
        case .yearly: "tech.mander.factum.pro.yearly"
        }
    }

    public init?(productID: String) {
        guard let plan = ProPlan.allCases.first(where: { $0.productID == productID }) else { return nil }
        self = plan
    }
}

public struct Entitlement: Hashable, Sendable, Codable {
    public var plan: ProPlan?
    public var expiresAt: Date?
    public var isTrial: Bool
    /// Billing retry grace period: still Pro although `expiresAt` has passed.
    public var isInGracePeriod: Bool

    public init(plan: ProPlan? = nil, expiresAt: Date? = nil, isTrial: Bool = false, isInGracePeriod: Bool = false) {
        self.plan = plan
        self.expiresAt = expiresAt
        self.isTrial = isTrial
        self.isInGracePeriod = isInGracePeriod
    }

    public static let free = Entitlement()

    public func isPro(at now: Date) -> Bool {
        guard plan != nil else { return false }
        if isInGracePeriod { return true }
        return expiresAt.map { $0 > now } ?? true
    }
}

/// Things that need Pro. Today's feat, GPS runs, the route, 30 days of Collection, one widget,
/// Your day and Your week (with their share images) are free and therefore not listed.
public enum ProFeature: String, Hashable, Sendable, Codable, CaseIterable {
    case fullHistory, monthAndYearFeats, targetFeat, spokenCountdown, watchApp, complications
    case allWidgets, extraShareStyles, recapVideo, olderRecaps
}
