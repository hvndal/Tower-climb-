import Foundation

/// A distance or height held in whole millimetres, so comparisons never suffer floating point drift.
public struct Length: Hashable, Sendable, Comparable, Codable {
    public var millimetres: Int64

    public init(millimetres: Int64) {
        self.millimetres = millimetres
    }

    /// Coded as a single integer of millimetres, both in the bundled JSON and in stored results.
    public init(from decoder: any Decoder) throws {
        millimetres = try decoder.singleValueContainer().decode(Int64.self)
    }

    public func encode(to encoder: any Encoder) throws {
        var container = encoder.singleValueContainer()
        try container.encode(millimetres)
    }

    /// For a person's measurement. Rounds DOWN to the millimetre below, never up.
    public init(personMetres metres: Double) {
        // The tiny offset stops 256.2 m from becoming 256 199 mm through binary representation.
        self.millimetres = Self.clamped((metres * 1000 + 1e-6).rounded(.down))
    }

    /// For a landmark or published size. Rounds to the nearest millimetre.
    public init(landmarkMetres metres: Double) {
        self.millimetres = Self.clamped((metres * 1000).rounded())
    }

    private static func clamped(_ value: Double) -> Int64 {
        guard value.isFinite, value > 0 else { return 0 }
        return Int64(min(value, 1e15))
    }

    public var metres: Double { Double(millimetres) / 1000 }

    public static let zero = Length(millimetres: 0)

    public static func < (lhs: Length, rhs: Length) -> Bool { lhs.millimetres < rhs.millimetres }
    public static func + (lhs: Length, rhs: Length) -> Length { Length(millimetres: lhs.millimetres + rhs.millimetres) }
    public static func - (lhs: Length, rhs: Length) -> Length { Length(millimetres: lhs.millimetres - rhs.millimetres) }
}

/// What a person actually covered, as a range. Distances are exact (`least == most`);
/// flights are a range because a flight is 3.0 to 3.048 metres.
public struct LengthRange: Hashable, Sendable, Codable {
    public var least: Length
    public var most: Length

    public init(least: Length, most: Length) {
        self.least = min(least, most)
        self.most = max(least, most)
    }

    public init(exact: Length) {
        self.init(least: exact, most: exact)
    }

    public init(personMetres metres: Double) {
        self.init(exact: Length(personMetres: metres))
    }

    public static let flightMinimumMillimetres: Int64 = 3000
    public static let flightMaximumMillimetres: Int64 = 3048

    public init(flights: Int) {
        let n = Int64(max(0, flights))
        self.init(
            least: Length(millimetres: n * Self.flightMinimumMillimetres),
            most: Length(millimetres: n * Self.flightMaximumMillimetres)
        )
    }
}
