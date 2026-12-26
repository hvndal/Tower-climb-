import FactumCore
import Testing

@testable import FactumRun

@Suite struct ChainTests {
    /// A dense made up catalogue: one feat every 90 m up to 50 km.
    private static let dense: [Feat] = (1...555).map {
        Fixture.feat("f\($0)", Double($0) * 90, kind: ["places", "sport", "history", "creatures"][$0 % 4])
    }

    /// With the brief's six feats every chain is the brief's chain, whatever the seed.
    @Test func theExampleCatalogueGivesTheBriefsChain() {
        for seed in UInt64(0)..<200 {
            let chain = ChainBuilder(seed: seed).chain(from: ExampleCatalog().feats.shuffled(), target: nil, region: nil)
            #expect(chain == Fixture.demoChain, "seed \(seed)")
        }
    }

    @Test(arguments: [UInt64(1), 42, 999, .max])
    func spacingGrowsWithDistanceAndNothingRepeats(seed: UInt64) {
        let chain = ChainBuilder(seed: seed).chain(from: Self.dense, target: nil, region: nil)
        #expect(Set(chain.map(\.featID)).count == chain.count)
        var previous = 0.0
        for link in chain {
            let gap = ChainSpacing.gap(after: previous)
            #expect(link.metres - previous >= gap.lowerBound)
            #expect(link.metres - previous <= gap.upperBound + 90)
            previous = link.metres
        }
        #expect(previous > 42_000)
    }

    @Test func theSameSeedRepeatsAndAnotherSeedDiffers() {
        let first = ChainBuilder(seed: 5).chain(from: Self.dense, target: nil, region: nil)
        #expect(first == ChainBuilder(seed: 5).chain(from: Self.dense.reversed(), target: nil, region: nil))
        var distinct = Set<[ChainLink]>()
        for seed in UInt64(0)..<20 {
            distinct.insert(Array(ChainBuilder(seed: seed).chain(from: Self.dense, target: nil, region: nil).prefix(5)))
        }
        #expect(distinct.count >= 18)
    }

    @Test(arguments: [90.0, 450, 2700, 5310, 21_060, 49_950])
    func theChosenTargetIsAlwaysInTheChain(metres: Double) {
        let target = "f\(Int(metres / 90))"
        for seed in UInt64(0)..<25 {
            let chain = ChainBuilder(seed: seed).chain(from: Self.dense, target: target, region: nil)
            #expect(chain.filter { $0.featID == target }.count == 1)
            #expect(chain.map(\.metres) == chain.map(\.metres).sorted())
            if let index = chain.firstIndex(where: { $0.featID == target }), index > 0 {
                let before = chain[index - 1].metres
                #expect(chain[index].metres - before >= ChainSpacing.gap(after: before).lowerBound)
            }
        }
    }

    @Test func aTargetOfASwitchedOffKindIsStillChased() {
        let feats = [Fixture.feat("a", 800, kind: "sport"), Fixture.feat("b", 1800, kind: "history")]
        let builder = ChainBuilder(seed: 1, excludedKinds: ["history"])
        #expect(builder.chain(from: feats, target: nil, region: nil).map(\.featID) == ["a"])
        #expect(builder.chain(from: feats, target: "b", region: nil).map(\.featID) == ["a", "b"])
    }

    @Test func onlyRunnableDistanceFeatsAreUsed() {
        let feats = [
            Fixture.feat("ok", 900),
            Fixture.feat("flights", 16, unit: .flights),
            Fixture.feat("height", 1700, metric: .climb),
            Fixture.feat("weekOnly", 2600, windows: [.week]),
            Fixture.feat("zero", 0),
            Fixture.feat("ok", 3600),
            Fixture.feat("chair", 4500, metric: .wheelchairDistance),
        ]
        #expect(ChainBuilder(seed: 1).chain(from: feats, target: "flights", region: nil).map(\.featID) == ["ok"])
        let chair = ChainBuilder(seed: 1, metrics: [.distance, .wheelchairDistance])
        #expect(chair.chain(from: feats, target: nil, region: nil).map(\.featID) == ["ok", "chair"])
    }

    @Test func homeFeatsAndFreshFeatsComeUpMoreOften() {
        let feats = [Fixture.feat("home", 800, regions: ["JP"]), Fixture.feat("away", 810)]
        func firstCounts(_ region: String?, recent: Set<String> = []) -> Int {
            (UInt64(0)..<600).filter { seed in
                ChainBuilder(seed: seed, recentFeatIDs: recent).chain(from: feats, target: nil, region: region).first?.featID == "home"
            }.count
        }
        #expect((250...350).contains(firstCounts(nil)))
        #expect((320...420).contains(firstCounts("JP")))
        #expect(firstCounts(nil, recent: ["home"]) < 150)
    }

    @Test func anEmptyCatalogueGivesAnEmptyChain() {
        #expect(ChainBuilder(seed: 1).chain(from: [], target: "x", region: nil).isEmpty)
    }
}
