/// The generator the surprise deck is shuffled with. `brief/data/shuffle-tests.csv` pins its output.
public struct SplitMix64: RandomNumberGenerator, Sendable {
    public var state: UInt64

    public init(state: UInt64) {
        self.state = state
    }

    public mutating func next() -> UInt64 {
        state &+= 0x9E37_79B9_7F4A_7C15
        var z = state
        z = (z ^ (z >> 30)) &* 0xBF58_476D_1CE4_E5B9
        z = (z ^ (z >> 27)) &* 0x94D0_49BB_1331_11EB
        return z ^ (z >> 31)
    }
}

extension BagCard {
    /// The order of one bag. Each recap type has its own bags.
    public static func shuffledBag(installSeed: UInt64, recapType: RecapType, bagNumber: Int) -> [BagCard] {
        let offset: UInt64 =
            switch recapType {
            case .day: 0
            case .week: 1_000_000
            case .month: 2_000_000
            }
        var random = SplitMix64(state: installSeed &+ offset &+ UInt64(bitPattern: Int64(bagNumber)))
        var bag = standardBag
        for i in stride(from: bag.count - 1, through: 1, by: -1) {
            let j = Int(random.next() % UInt64(i + 1))
            bag.swapAt(i, j)
        }
        return bag
    }
}
