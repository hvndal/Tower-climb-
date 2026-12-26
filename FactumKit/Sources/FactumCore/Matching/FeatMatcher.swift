import Foundation

/// Year and Collection matching of feats. Day, week and month recaps use the comparison engine
/// instead; this keeps the first build's rules: at least 98% of the feat, the closest one first,
/// no repeat within 60 days while a good alternative exists, and local feats a little higher.
///
/// Wording: "You did a ..." is gone. A feat between 98% and 100% must be worded as "almost", see
/// `verdict(for:in:)`.
public struct FeatMatcher: FeatMatching {
    public static let noRepeatDays = 60
    /// An unseen feat only replaces a recently seen one if it is at least this close compared to it.
    static let goodAlternative = 0.5
    static let localBoost = 0.02

    public init() {}

    /// The person's value in the feat's unit and the feat's value, both in thousandths.
    private func amounts(_ feat: Feat, _ snapshot: ActivitySnapshot) -> (person: Int64, feat: Int64)? {
        let target = Length(landmarkMetres: feat.value).millimetres
        let person: Double
        switch (feat.unit, feat.metric) {
        case (.flights, _):
            if snapshot.usesWheelchair { return nil }
            person = Double(snapshot.flightsClimbed)
        case (.metres, .distance): person = snapshot.headlineMetres
        case (.metres, .wheelchairDistance):
            if !snapshot.usesWheelchair { return nil }
            person = snapshot.wheelchairMetres
        case (.metres, .climb):
            // The least height the flights can be, so a height is never overstated.
            if snapshot.usesWheelchair { return nil }
            person = Double(snapshot.flightsClimbed) * Double(LengthRange.flightMinimumMillimetres) / 1000
        case (.metres, .swim): person = snapshot.swimmingMetres
        case (.metres, .cycle): person = snapshot.cyclingMetres
        }
        guard target > 0 else { return nil }
        return (Length(personMetres: person).millimetres, target)
    }

    /// `.times` when the feat was reached, `.almost` from 98%, else `.none`.
    public func verdict(for feat: Feat, in snapshot: ActivitySnapshot) -> Verdict {
        guard let (person, target) = amounts(feat, snapshot) else { return .none }
        if person >= target { return Verdict(kind: .times, count: 1) }
        return 100 * person >= 98 * target ? Verdict(kind: .almost, count: 1) : .none
    }

    public func match(_ snapshot: ActivitySnapshot, feats: [Feat], collection: [CollectionEntry], today: DayStamp, region: String?) -> Feat? {
        var lastShown: [String: DayStamp] = [:]
        for entry in collection { lastShown[entry.itemID] = max(lastShown[entry.itemID] ?? entry.day, entry.day) }
        let newest = collection.max { $0.day < $1.day }
        let lastKind = newest.flatMap { entry in feats.first { $0.id == entry.itemID }?.kind }

        struct Option {
            var feat: Feat
            var reached: Bool
            var closeness: Double
            var score: Double
        }
        let options: [Option] = feats.compactMap { feat in
            guard feat.windows.contains(snapshot.period.kind), let (person, target) = amounts(feat, snapshot),
                100 * person >= 98 * target
            else { return nil }
            let closeness = min(1, Double(target) / Double(person))
            let isLocal = region.map { feat.regions.contains($0) } ?? false
            return Option(feat: feat, reached: person >= target, closeness: closeness, score: closeness + (isLocal ? Self.localBoost : 0))
        }
        guard let closest = options.map(\.closeness).max() else { return nil }
        let fresh = options.filter { option in
            guard option.closeness >= closest * Self.goodAlternative else { return false }
            guard let day = lastShown[option.feat.id] else { return true }
            return today.dayNumber - day.dayNumber > Self.noRepeatDays
        }
        func order(_ a: Option, _ b: Option) -> Bool {
            if a.reached != b.reached { return a.reached }
            if a.score != b.score { return a.score > b.score }
            let seenA = lastShown[a.feat.id]?.dayNumber ?? .min
            let seenB = lastShown[b.feat.id]?.dayNumber ?? .min
            if seenA != seenB { return seenA < seenB }
            let variedA = a.feat.kind != lastKind
            let variedB = b.feat.kind != lastKind
            if variedA != variedB { return variedA }
            return a.feat.id < b.feat.id
        }
        return (fresh.isEmpty ? options : fresh).min(by: order)?.feat
    }
}
