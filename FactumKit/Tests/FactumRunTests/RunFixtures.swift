import FactumCore
import Foundation

@testable import FactumRun

enum Fixture {
    static let start = Date(timeIntervalSinceReferenceDate: 800_000_000)
    static let metresPerDegree = 6_371_008.8 * Double.pi / 180

    /// The brief's chain, at its distances.
    static let demoChain = ExampleData.chainFeats.map { ChainLink(featID: $0.id, metres: $0.value) }
    static let fiveDemoFeats = [
        "apollo11_whole_walk", "champs_elysees_length", "golden_gate_length", "york_city_walls", "zoo_elephant_day",
    ]

    /// A point `north` and `east` metres from a spot near the equator.
    static func sample(
        north: Double, east: Double = 0, at seconds: Double, accuracy: Double = 5, speed: Double? = 2.8,
        reduced: Bool = false
    ) -> LocationSample {
        LocationSample(
            latitude: north / metresPerDegree, longitude: east / metresPerDegree, horizontalAccuracy: accuracy,
            timestamp: start.addingTimeInterval(seconds), speed: speed, isReducedAccuracy: reduced
        )
    }

    /// Running north at a steady pace, one sample a second, for the given seconds.
    static func straight(_ seconds: ClosedRange<Int>, speed: Double = 2.8, accuracy: Double = 5, reportsSpeed: Bool = true) -> [LocationSample] {
        seconds.map {
            sample(north: Double($0) * speed, at: Double($0), accuracy: accuracy, speed: reportsSpeed ? speed : nil)
        }
    }

    static func step(_ metres: Double, at seconds: Double) -> StepDistanceSample {
        StepDistanceSample(metres: metres, timestamp: start.addingTimeInterval(seconds))
    }

    static func feat(
        _ id: String, _ metres: Double, kind: String = "", regions: [String] = [], unit: FeatUnit = .metres,
        metric: ComparisonMetric = .distance, windows: [PeriodKind] = [.day, .run]
    ) -> Feat {
        Feat(id: id, metric: metric, value: metres, unit: unit, windows: windows, kind: kind, regions: regions)
    }

    /// Repeatable Gaussian noise.
    struct Noise {
        private var random: ChainRandom
        init(seed: UInt64) { random = ChainRandom(state: seed) }

        mutating func gaussian(_ deviation: Double) -> Double {
            let u = max(random.unit(), 1e-12)
            let v = random.unit()
            return deviation * (-2 * log(u)).squareRoot() * cos(2 * .pi * v)
        }
    }
}

extension RunTracker {
    mutating func feed(_ samples: [LocationSample]) -> [RunEvent] {
        samples.flatMap { add($0) }
    }
}

extension [RunEvent] {
    var hitIDs: [String] {
        compactMap { if case .hit(let hit) = $0 { hit.featID } else { nil } }
    }
    var countdownIDs: [String] {
        compactMap { if case .countdownEntered(let id, _) = $0 { id } else { nil } }
    }
    var record: RunRecord? {
        compactMap { if case .ended(let record) = $0 { record } else { nil } }.first
    }
}
