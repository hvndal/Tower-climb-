import FactumCore

/// How far apart hits should be, depending on how far into the run they are.
public struct ChainSpacing: Hashable, Sendable {
    public static func gap(after metres: Double) -> ClosedRange<Double> {
        switch metres {
        case ..<10_000: 500...1500
        case ..<21_000: 1000...2500
        case ..<42_000: 2000...5000
        default: 3000...8000
        }
    }
}

/// Picks the feats a run will pass. The same seed gives the same chain; use a new seed for every
/// run so the same route does not feel the same twice.
public struct ChainBuilder: ChainBuilding, Sendable {
    public var seed: UInt64
    /// `Feat.kind` values the person switched off. A chosen target ignores this.
    public var excludedKinds: Set<String>
    /// Feats from the last run or two, picked less often.
    public var recentFeatIDs: Set<String>
    /// Wheelchair users may also want `.wheelchairDistance`.
    public var metrics: Set<ComparisonMetric>

    public init(
        seed: UInt64, excludedKinds: Set<String> = [], recentFeatIDs: Set<String> = [],
        metrics: Set<ComparisonMetric> = [.distance]
    ) {
        self.seed = seed
        self.excludedKinds = excludedKinds
        self.recentFeatIDs = recentFeatIDs
        self.metrics = metrics
    }

    public func chain(from feats: [Feat], target: String?, region: String?) -> [ChainLink] {
        var seen: Set<String> = []
        let runnable = feats
            .filter { feat in
                guard let metres = feat.metres, metres > 0, metrics.contains(feat.metric), feat.windows.contains(.run)
                else { return false }
                return seen.insert(feat.id).inserted
            }
            .sorted { ($0.value, $0.id) < ($1.value, $1.id) }

        var wanted = runnable.first { $0.id == target }
        let pool = runnable.filter { !excludedKinds.contains($0.kind) && $0.id != wanted?.id }

        var random = ChainRandom(state: seed)
        var links: [ChainLink] = []
        var cursor = 0.0
        var lastKind = ""
        var start = 0

        while true {
            let gap = ChainSpacing.gap(after: cursor)
            while start < pool.count, pool[start].value < cursor + gap.lowerBound { start += 1 }
            var candidates = pool[start...]
            if let wanted {
                // Leave room before the chosen feat.
                candidates = candidates.prefix { $0.value <= wanted.value - gap.lowerBound }
            }
            if let first = candidates.first {
                let limit = max(cursor + gap.upperBound, first.value)
                let window = Array(candidates.prefix { $0.value <= limit })
                let feat = pick(from: window, cursor: cursor, gap: gap, region: region, lastKind: lastKind, random: &random)
                links.append(ChainLink(featID: feat.id, metres: feat.value))
                cursor = feat.value
                lastKind = feat.kind
            } else if let chosen = wanted {
                links.append(ChainLink(featID: chosen.id, metres: chosen.value))
                cursor = chosen.value
                lastKind = chosen.kind
                wanted = nil
            } else {
                return links
            }
        }
    }

    /// `window` is sorted by distance and not empty.
    private func pick(
        from window: [Feat], cursor: Double, gap: ClosedRange<Double>, region: String?, lastKind: String,
        random: inout ChainRandom
    ) -> Feat {
        func weight(_ feat: Feat) -> Double {
            var weight = 1.0
            if let region, feat.regions.contains(region) { weight *= 1.5 }
            if feat.photoID != nil { weight *= 1.5 }
            if recentFeatIDs.contains(feat.id) { weight *= 0.2 }
            if !lastKind.isEmpty, feat.kind == lastKind { weight *= 0.5 }
            return weight
        }

        var options = window
        var weights = window.map(weight)
        if window.count <= 2 {
            // With so few, do not jump over one that could still be hit on the way to the other.
            if window.count == 2, window[1].value - window[0].value >= gap.lowerBound { return window[0] }
        } else {
            let aim = cursor + gap.lowerBound + random.unit() * (gap.upperBound - gap.lowerBound)
            weights = zip(options, weights).map { feat, weight in
                weight / (1 + abs(feat.value - aim) / (gap.lowerBound / 4))
            }
        }

        var roll = random.unit() * weights.reduce(0, +)
        for (index, weight) in weights.enumerated() {
            roll -= weight
            if roll < 0 { return options[index] }
        }
        return options.removeLast()
    }
}

/// SplitMix64.
struct ChainRandom: Sendable {
    var state: UInt64

    mutating func next() -> UInt64 {
        state &+= 0x9E37_79B9_7F4A_7C15
        var z = state
        z = (z ^ (z >> 30)) &* 0xBF58_476D_1CE4_E5B9
        z = (z ^ (z >> 27)) &* 0x94D0_49BB_1331_11EB
        return z ^ (z >> 31)
    }

    /// 0 up to but not including 1.
    mutating func unit() -> Double { Double(next() >> 11) * 0x1.0p-53 }
}
