import FactumCore
import FactumRun
import Foundation
import Testing

@testable import FactumSystem

@MainActor
@Suite struct RunControllerTests {
    let start = Fixtures.date(Fixtures.today, hour: 8)
    let chain = [ChainLink(featID: "a", metres: 1006), ChainLink(featID: "b", metres: 2737)]
    let recorder = NoopWorkoutRecorder()

    func make(
        authorization: LocationAuthorization = .whenInUse, metres: Double = 3000, recorder: NoopWorkoutRecorder? = nil
    ) -> (RunController, SimulatedLocationSource) {
        let location = SimulatedLocationSource(
            timeScale: 5000, samples: SimulatedRoute.samples(start: start, metres: metres), authorization: authorization)
        let start = start
        let run = RunController(
            location: location, steps: NoStepDistanceSource(), recorder: recorder ?? self.recorder, now: { start })
        return (run, location)
    }

    func wait(until condition: () -> Bool) async {
        for _ in 0..<1000 where !condition() { try? await Task.sleep(for: .milliseconds(10)) }
    }

    @Test func locationStopsTheMomentTheRunEnds() async {
        let (run, location) = make()
        var saved: [RunRecord] = []
        run.onFinish = { saved.append($0) }
        #expect(await location.isActive == false)
        await run.start(chain: chain, activity: .run)
        #expect(await location.isActive)
        await wait { (run.state?.hits.count ?? 0) == 2 }
        let record = await run.end()
        #expect(await location.isActive == false)
        #expect(record?.hits.map(\.featID) == ["a", "b"])
        #expect((record?.metres ?? 0) >= 2737)
        #expect(record?.route.isEmpty == false)
        #expect(saved == [record].compactMap { $0 })
        #expect(run.finished == record)
        #expect(await recorder.savedCount == 1)
        #expect(await recorder.routeSampleCount == record?.route.count)
    }

    @Test func withoutLocationPermissionNothingIsTurnedOn() async {
        let (run, location) = make(authorization: .denied)
        await run.start(chain: chain, activity: .walk)
        #expect(run.state?.phase == .running)
        #expect(run.state?.usesGPS == false)
        #expect(await location.isActive == false)
        await run.discard()
        #expect(run.state == nil)
        #expect(await recorder.discardedCount == 1)
    }

    @Test func theRunInProgressIsSavedAndClearedForRecovery() async {
        let (run, _) = make()
        var saved: RunState?
        run.persist = { saved = $0 }
        await run.start(chain: chain, activity: .run)
        await wait { (run.state?.hits.count ?? 0) >= 1 }
        #expect(saved?.hits.first?.featID == "a")
        await run.end()
        #expect(saved == nil)
    }

    @Test func aSurvivingSessionCarriesTheRunOn() async {
        let surviving = NoopWorkoutRecorder(recoverable: .run)
        let (run, location) = make(recorder: surviving)
        let state = RunState(phase: .running, startedAt: start.addingTimeInterval(-600), elapsed: 600, metres: 1500, chain: chain)
        #expect(await run.recover(saved: state))
        #expect(run.state?.id == state.id)
        #expect((run.state?.metres ?? 0) >= 1500)
        #expect(await location.isActive)
        await run.end()
        #expect(await location.isActive == false)
    }

    @Test func withoutASessionWhatWasRunIsStillKept() async {
        let (run, location) = make()
        var saved: [RunRecord] = []
        run.onFinish = { saved.append($0) }
        let state = RunState(phase: .running, startedAt: start, elapsed: 500, metres: 1500, chain: chain)
        #expect(await run.recover(saved: state) == false)
        #expect(saved.map(\.metres) == [1500])
        #expect(run.state == nil)
        #expect(await location.isActive == false)
    }

    @Test func theSavedRunIsClearedOnlyOnceTheRecordIsStored() async {
        let (run, _) = make()
        var saved: RunState?
        var savedWhileStoring: RunState?
        run.persist = { saved = $0 }
        run.onFinish = { _ in savedWhileStoring = saved }
        await run.start(chain: chain, activity: .run)
        await run.end()
        #expect(savedWhileStoring?.phase == .ended)
        #expect(saved == nil)
    }

    @Test func aRunThatHadEndedIsStoredAndNotCarriedOn() async {
        let surviving = NoopWorkoutRecorder(recoverable: .run)
        let (run, location) = make(recorder: surviving)
        var stored: [RunRecord] = []
        run.onFinish = { stored.append($0) }
        let state = RunState(phase: .ended, startedAt: start, elapsed: 500, metres: 1500, chain: chain)
        #expect(await run.recover(saved: state) == false)
        #expect(stored.map(\.id) == [state.id])
        #expect(run.state == nil)
        #expect(await location.isActive == false)
        #expect(await surviving.savedCount == 1)
    }

    @Test func noRunStartsWhileTheLastOneIsBeingSaved() async {
        let (run, location) = make()
        let chain = chain
        run.onFinish = { _ in
            await run.start(chain: chain, activity: .walk)
            run.dismissSummary()
        }
        await run.start(chain: chain, activity: .run)
        let record = await run.end()
        #expect(run.state?.phase == .ended)
        #expect(run.finished == record)
        #expect(await location.isActive == false)
    }

    @Test func aWorkoutTheSystemEndsStopsCountingAsRecorded() async {
        let recorder = EndingRecorder()
        let location = SimulatedLocationSource(timeScale: 5000, samples: [], authorization: .whenInUse)
        let start = start
        let run = RunController(location: location, steps: NoStepDistanceSource(), recorder: recorder, now: { start })
        await run.start(chain: chain, activity: .run)
        #expect(run.isWorkoutRecording)
        await recorder.endBySystem()
        #expect(!run.isWorkoutRecording)
        #expect(run.state?.phase == .running)
        await run.discard()
    }
}

/// A workout that another app can end.
private actor EndingRecorder: InterruptibleWorkoutRecording {
    private var handler: (@Sendable () async -> Void)?

    func setInterruptionHandler(_ handler: @escaping @Sendable () async -> Void) { self.handler = handler }
    func endBySystem() async { await handler?() }
    func start(_ activity: RunActivity, at date: Date) {}
    func pause() {}
    func resume() {}
    func addRoute(_ samples: [LocationSample]) {}
    func end(at date: Date) {}
    func discard() {}
    func recover() -> RunActivity? { nil }
}
