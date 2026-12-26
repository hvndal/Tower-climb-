import Foundation

public enum RunActivity: String, Hashable, Sendable, Codable, CaseIterable {
    case run, walk
}

public enum RunPhase: String, Hashable, Sendable, Codable {
    case ready, running, paused, ended
}

public enum RunRules {
    /// The countdown starts this far before a feat.
    public static let soCloseMetres: Double = 300
    /// How long the hit screen stays.
    public static let hitDisplaySeconds: TimeInterval = 4
}

public struct ChainLink: Hashable, Sendable, Codable {
    public var featID: String
    /// Cumulative run distance at which the feat is hit.
    public var metres: Double

    public init(featID: String, metres: Double) {
        self.featID = featID
        self.metres = metres
    }
}

public struct RunHit: Hashable, Sendable, Codable {
    public var featID: String
    /// The feat's distance.
    public var metres: Double
    public var elapsed: TimeInterval
    public var date: Date
    /// Where the runner was, for the pin on the finish map. Nil without GPS.
    public var location: RoutePoint?

    public init(featID: String, metres: Double, elapsed: TimeInterval, date: Date, location: RoutePoint? = nil) {
        self.featID = featID
        self.metres = metres
        self.elapsed = elapsed
        self.date = date
        self.location = location
    }
}

/// What the live screen should show right now.
public enum RunDisplay: Hashable, Sendable, Codable {
    case cruising
    case soClose(featID: String, remainingMetres: Double)
    case hit(featID: String)
}

public struct RunState: Identifiable, Hashable, Sendable, Codable {
    public var id: UUID
    public var activity: RunActivity
    public var phase: RunPhase
    public var startedAt: Date?
    /// Moving time, pauses excluded.
    public var elapsed: TimeInterval
    /// Filtered distance. Only this drives countdowns and hits.
    public var metres: Double
    public var chain: [ChainLink]
    public var hits: [RunHit]
    public var targetFeatID: String?
    public var usesGPS: Bool
    public var display: RunDisplay

    public init(
        id: UUID = UUID(), activity: RunActivity = .run, phase: RunPhase = .ready, startedAt: Date? = nil,
        elapsed: TimeInterval = 0, metres: Double = 0, chain: [ChainLink] = [], hits: [RunHit] = [],
        targetFeatID: String? = nil, usesGPS: Bool = true, display: RunDisplay = .cruising
    ) {
        self.id = id
        self.activity = activity
        self.phase = phase
        self.startedAt = startedAt
        self.elapsed = elapsed
        self.metres = metres
        self.chain = chain
        self.hits = hits
        self.targetFeatID = targetFeatID
        self.usesGPS = usesGPS
        self.display = display
    }

    public var next: ChainLink? {
        chain.first { link in !hits.contains { $0.featID == link.featID } }
    }

    public var remainingMetres: Double? { next.map { max(0, $0.metres - metres) } }

    public var secondsPerKilometre: Double? { metres >= 50 ? elapsed / (metres / 1000) : nil }
}

public enum RunEvent: Hashable, Sendable {
    case started
    case countdownEntered(featID: String, remainingMetres: Double)
    case hit(RunHit)
    case paused
    case resumed
    case ended(RunRecord)
}

public struct RoutePoint: Hashable, Sendable, Codable {
    public var latitude: Double
    public var longitude: Double

    public init(latitude: Double, longitude: Double) {
        self.latitude = latitude
        self.longitude = longitude
    }
}

/// A finished run as stored on the device.
public struct RunRecord: Identifiable, Hashable, Sendable, Codable {
    public var id: UUID
    public var activity: RunActivity
    public var startedAt: Date
    public var endedAt: Date
    public var movingSeconds: TimeInterval
    public var metres: Double
    public var hits: [RunHit]
    public var route: [RoutePoint]

    public init(id: UUID, activity: RunActivity, startedAt: Date, endedAt: Date, movingSeconds: TimeInterval, metres: Double, hits: [RunHit], route: [RoutePoint]) {
        self.id = id
        self.activity = activity
        self.startedAt = startedAt
        self.endedAt = endedAt
        self.movingSeconds = movingSeconds
        self.metres = metres
        self.hits = hits
        self.route = route
    }
}
