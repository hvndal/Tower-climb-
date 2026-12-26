import Foundation

public enum RecapType: String, Hashable, Sendable, Codable, CaseIterable, CodingKeyRepresentable {
    case day, week, month
}

/// A card in the surprise bag: a deck, or "home" (a local comparison).
public enum BagCard: Hashable, Sendable, Codable, CustomStringConvertible {
    case home
    case deck(Deck)

    /// The unshuffled bag of eleven. The order matters: the shuffle starts from it.
    public static let standardBag: [BagCard] = [
        .deck(.places), .deck(.sport), .deck(.space), .deck(.creatures), .deck(.food),
        .deck(.transport), .deck(.deep), .deck(.science), .deck(.odd), .home, .home,
    ]

    public var description: String {
        switch self {
        case .home: "home"
        case .deck(let deck): deck.rawValue
        }
    }

    public init?(name: String) {
        if name == "home" { self = .home } else if let deck = Deck(rawValue: name) { self = .deck(deck) } else { return nil }
    }

    public init(from decoder: any Decoder) throws {
        let container = try decoder.singleValueContainer()
        let name = try container.decode(String.self)
        guard let card = BagCard(name: name) else {
            throw DecodingError.dataCorruptedError(in: container, debugDescription: "Unknown bag card \(name)")
        }
        self = card
    }

    public func encode(to encoder: any Encoder) throws {
        var container = encoder.singleValueContainer()
        try container.encode(description)
    }
}

/// Where one recap type is in its bags.
public struct DeckState: Hashable, Sendable, Codable {
    public var seed: UInt64
    public var bagNumber: Int
    /// Cards not yet drawn from the current bag, next card first.
    public var remaining: [BagCard]

    public init(seed: UInt64, bagNumber: Int = 0, remaining: [BagCard] = []) {
        self.seed = seed
        self.bagNumber = bagNumber
        self.remaining = remaining
    }
}

public struct ShownEntry: Hashable, Sendable, Codable {
    public var comparisonID: String
    public var recapType: RecapType
    public var day: DayStamp
    /// Day number, week number or month number, according to `recapType`.
    public var periodNumber: Int
    public var verdict: VerdictKind
    public var card: RecapCardKind
    public var deck: Deck

    public init(comparisonID: String, recapType: RecapType, day: DayStamp, periodNumber: Int, verdict: VerdictKind, card: RecapCardKind, deck: Deck) {
        self.comparisonID = comparisonID
        self.recapType = recapType
        self.day = day
        self.periodNumber = periodNumber
        self.verdict = verdict
        self.card = card
        self.deck = deck
    }
}

/// Everything the dealer remembers. The install seed is chosen once on the device.
public struct DeckHistory: Hashable, Sendable, Codable {
    public var states: [RecapType: DeckState]
    public var shown: [ShownEntry]

    public init(states: [RecapType: DeckState] = [:], shown: [ShownEntry] = []) {
        self.states = states
        self.shown = shown
    }
}
