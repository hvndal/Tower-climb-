import FactumCore
import FactumSystem
import Foundation
import Testing

@testable import Factum

/// The app model driven the way the screens drive it, with the example data of demo mode.
/// Purchases are tested with StoreKitTest elsewhere.
@MainActor
@Suite(.serialized) struct AppFlowTests {
    private func model(_ extra: [String] = []) async -> AppModel {
        let arguments = ["-factum.demo", "-factum.reset", "-factum.seed", "1"] + extra
        let options = LaunchOptions(arguments: arguments)
        var services = AppServices.demo(options: options)
        // Its own defaults: the host app and other suites write to the app group too.
        services.shared = SharedStore(suiteName: "tech.mander.factum.tests.flow")
        let model = AppModel(options: options, services: services)
        await model.start()
        return model
    }

    // MARK: Today

    @Test func exampleDayTellsTheStoryOfTheDesign() async throws {
        let model = await model()
        await model.loadToday()
        let comparison = try #require(model.todayState.comparison)
        #expect(comparison.comparisonID == "colosseum_lap")
        #expect(model.sentence(for: comparison) == "You almost circled the Colosseum ten times.")
        #expect(model.sentence(for: comparison, voice: .me) == "I almost circled the Colosseum ten times.")
        #expect(model.revealPending)

        // What the widgets read.
        #expect(model.shared.todaySummary?.itemID == "colosseum_lap")
        #expect(model.shared.todaySummary?.isExample == true)

        await model.markRevealed()
        #expect(!model.revealPending)
        #expect(model.settings.revealCount == 1)
        #expect(model.collection.map(\.itemID) == ["colosseum_lap"])
    }

    @Test func pausedRecapsShowNumbersOnly() async {
        let model = await model()
        await model.updateSettings { $0.recapsPaused = true }
        await model.loadToday()
        guard case .paused = model.todayState else {
            Issue.record("expected paused, got \(model.todayState)")
            return
        }
        #expect(await model.recap(.day, containing: model.today) == .paused)
    }

    // MARK: Recaps

    @Test func yourDayHasItsFiveCards() async throws {
        let model = await model()
        let recap = try #require(await model.recap(.day, containing: model.today).recap)
        #expect(recap.cards.map(\.kind) == [.yourNumber, .forComparison, .detail, .twist, .share])
    }

    @Test func yourWeekHasItsSevenCards() async throws {
        let model = await model()
        let recap = try #require(await model.recap(.week, containing: model.today).recap)
        #expect(recap.cards.map(\.kind) == [.yourWeek, .forComparison, .bestDay, .climb, .yourType, .oddOne, .share])
    }

    @Test func monthNeedsPro() async {
        let free = await model()
        #expect(await free.recap(.month, containing: free.today) == .locked(.monthAndYearFeats))
        let pro = await model(["-factum.pro"])
        #expect(pro.isPro)
        #expect(await pro.recap(.month, containing: pro.today).recap != nil)
    }

    @Test func wheelchairRecapNeverCountsStepsOrFlights() async throws {
        let model = await model()
        await model.updateSettings { $0.wheelchairOverride = true }
        let recap = try #require(await model.recap(.day, containing: model.today).recap)
        #expect(recap.number.usesWheelchair)
        #expect(recap.number.steps == 0)
        #expect(recap.number.flights == 0)
        #expect(recap.card(.twist) == nil)
    }

    // MARK: Run

    /// The 5.36 km simulated run passes each of the five feats once, and location is off after End.
    @Test(.timeLimit(.minutes(2))) func simulatedRunHitsFiveFeatsAndStopsLocation() async throws {
        let model = await model(["-factum.simulatedRun", "-factum.timeScale", "2000"])
        let location = try #require(model.location as? SimulatedLocationSource)
        #expect(await location.isActive == false)

        await model.startRun(activity: .run)
        #expect(await location.isActive)
        // It takes a second or two; the time limit above catches a run that never gets there.
        while (model.run.state?.metres ?? 0) < 5300 {
            try await Task.sleep(for: .milliseconds(100))
        }

        let five = Array(DemoData.chainFeatIDs.prefix(5))
        #expect(model.run.state?.hits.map(\.featID) == five)

        let record = try #require(await model.run.end())
        #expect(await location.isActive == false)
        #expect(record.hits.map(\.featID) == five)
        for hit in record.hits {
            #expect(hit.location != nil)
        }
        #expect(record.route.count > 100)
        #expect(model.run.finished?.id == record.id)
        #expect(model.runs.map(\.id) == [record.id])
        #expect(Set(model.collection.map(\.itemID)) == Set(five))

        model.run.dismissSummary()
        #expect(model.run.finished == nil)
    }

    // MARK: Pro and data

    @Test func paywallWaitsForTheFirstRevealAndNeverInterruptsARun() async {
        let model = await model()
        #expect(!model.shouldShowPaywall(.proFeature(.targetFeat)))
        await model.loadToday()
        await model.markRevealed()
        #expect(model.shouldShowPaywall(.proFeature(.targetFeat)))

        await model.startRun(activity: .walk)
        #expect(!model.shouldShowPaywall(.proFeature(.targetFeat)))
        await model.run.discard()
        #expect(!model.run.isActive)
    }

    @Test func deleteAllDataEmptiesTheApp() async {
        let model = await model()
        await model.loadToday()
        await model.markRevealed()
        #expect(!model.collection.isEmpty)
        await model.deleteAllData()
        #expect(model.collection.isEmpty)
        #expect(model.runs.isEmpty)
        #expect(model.settings.revealCount == 0)
        #expect(model.shared.todaySummary == nil)
    }
}
