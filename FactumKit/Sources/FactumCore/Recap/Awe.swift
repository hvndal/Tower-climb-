/// The short line above a result, so it lands as "you did that much?" and not as a readout. It is
/// picked from how big the result is, and stays the same for the same result on the same day.
public enum Awe {
    public enum Tier: String, CaseIterable, Sendable {
        /// Five times over or more.
        case huge
        case done
        /// Not quite there.
        case near
        /// Under 100 metres.
        case tiny

        public var lines: Int { self == .tiny ? 2 : 3 }
    }

    public static func tier(_ verdict: Verdict, metres: Double) -> Tier? {
        guard verdict.isTrue else { return nil }
        if metres < 100 { return .tiny }
        if verdict.kind == .almost { return .near }
        return verdict.count >= 5 ? .huge : .done
    }

    /// The string catalog key, such as "awe.huge.2".
    public static func key(_ verdict: Verdict, metres: Double, itemID: String, day: Int) -> String? {
        guard let tier = tier(verdict, metres: metres) else { return nil }
        // Not `hashValue`, which changes with every launch.
        let seed = itemID.unicodeScalars.reduce(abs(day % 1000)) { $0 + Int($1.value) }
        return "awe.\(tier.rawValue).\(seed % tier.lines + 1)"
    }
}
