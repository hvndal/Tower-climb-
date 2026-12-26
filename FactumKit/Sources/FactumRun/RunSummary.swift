import FactumCore
import Foundation

/// The finish screen: what was hit. It deliberately holds nothing about what was not.
public struct RunSummary: Hashable, Sendable {
    public struct Pin: Hashable, Sendable, Identifiable {
        public var featID: String
        public var location: RoutePoint
        /// Drawn in lime; the others are white.
        public var isLast: Bool
        public var id: String { featID }
    }

    public var activity: RunActivity
    public var metres: Double
    public var movingSeconds: TimeInterval
    /// In the order they were hit.
    public var hits: [RunHit]
    /// Empty without GPS.
    public var route: [RoutePoint]
    public var pins: [Pin]

    public var featCount: Int { hits.count }

    public init(record: RunRecord) {
        activity = record.activity
        metres = record.metres
        movingSeconds = record.movingSeconds
        hits = record.hits
        route = record.route
        let lastID = record.hits.last?.featID
        pins = record.hits.compactMap { hit in
            hit.location.map { Pin(featID: hit.featID, location: $0, isLast: hit.featID == lastID) }
        }
    }
}

extension RunState {
    /// 0...1 from the last hit (or the start) to the next feat, for the lime line.
    public var progressToNext: Double {
        guard let next else { return 1 }
        let from = hits.map(\.metres).max() ?? 0
        guard next.metres > from else { return 1 }
        return min(1, max(0, (metres - from) / (next.metres - from)))
    }
}
