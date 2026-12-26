import XCTest
@testable import Escapement

final class SpringSolverTests: XCTestCase {
    func testUnderdampedConvergesAndOvershoots() {
        let p = SpringParameters(duration: 0.42, bounce: 0.32)
        let m = SpringSolver.analyze(params: p)
        XCTAssertGreaterThan(m.peakOvershootPercent, 1.0)
        XCTAssertLessThan(m.settlingTime, 1.5)
        XCTAssertGreaterThanOrEqual(m.zeroCrossingTimes.count, 1)
        let finalState = SpringSolver.state(at: 4.0, params: p)
        XCTAssertEqual(finalState.position, 1.0, accuracy: 1e-4)
        XCTAssertEqual(finalState.velocity, 0.0, accuracy: 1e-4)
    }

    func testCriticallyDampedNoOvershoot() {
        let p = SpringParameters(duration: 0.50, bounce: 0.0)
        let m = SpringSolver.analyze(params: p)
        XCTAssertLessThan(m.peakOvershootPercent, 0.05)
        XCTAssertEqual(m.dampingRatio, 1.0, accuracy: 1e-6)
        let end = SpringSolver.state(at: 3.0, params: p)
        XCTAssertEqual(end.position, 1.0, accuracy: 1e-4)
    }

    func testOverdampedConvergesMonotonically() {
        let p = SpringParameters(duration: 0.65, bounce: -0.35, mass: 1.4)
        let m = SpringSolver.analyze(params: p)
        XCTAssertEqual(m.peakOvershootPercent, 0.0, accuracy: 1e-6)
        XCTAssertGreaterThan(m.dampingRatio, 1.3)
        let mid = SpringSolver.state(at: 0.25, params: p)
        XCTAssertGreaterThan(mid.position, 0.0)
        XCTAssertLessThan(mid.position, 1.0)
        let end = SpringSolver.state(at: 4.0, params: p)
        XCTAssertEqual(end.position, 1.0, accuracy: 1e-3)
    }

    func testPerceptualPhysicalRoundTrip() {
        let orig = SpringParameters(duration: 0.48, bounce: 0.24, mass: 1.5, initialVelocity: 2.0)
        let rebuilt = SpringParameters.fromPhysical(
            mass: orig.mass,
            stiffness: orig.stiffness,
            damping: orig.damping,
            initialVelocity: orig.initialVelocity
        )
        XCTAssertEqual(rebuilt.duration, orig.duration, accuracy: 1e-4)
        XCTAssertEqual(rebuilt.bounce, orig.bounce, accuracy: 1e-4)
        XCTAssertEqual(rebuilt.mass, orig.mass, accuracy: 1e-4)
        XCTAssertEqual(rebuilt.initialVelocity, orig.initialVelocity, accuracy: 1e-4)
    }

    func testMidFlightInterruptionContinuity() {
        let p = SpringParameters(duration: 0.45, bounce: 0.30)
        let mid = SpringSolver.state(at: 0.14, from: 0.0, velocity: 0.0, target: 1.0, params: p)
        let reversedStart = SpringSolver.state(at: 0.0, from: mid.position, velocity: mid.velocity, target: 0.0, params: p)
        XCTAssertEqual(reversedStart.position, mid.position, accuracy: 1e-12)
        XCTAssertEqual(reversedStart.velocity, mid.velocity, accuracy: 1e-12)
        let tinyStep = SpringSolver.state(at: 0.001, from: mid.position, velocity: mid.velocity, target: 0.0, params: p)
        XCTAssertEqual(tinyStep.position, mid.position, accuracy: 0.02)
        XCTAssertEqual(tinyStep.velocity, mid.velocity, accuracy: 0.5)
    }

    func testExtremeAndNonFiniteInputsClampedSafely() {
        let bad = SpringParameters(duration: .nan, bounce: 999.0, mass: -5.0, initialVelocity: .infinity)
        XCTAssertTrue(bad.duration.isFinite)
        XCTAssertTrue(bad.bounce.isFinite)
        XCTAssertTrue(bad.mass.isFinite)
        XCTAssertTrue(bad.initialVelocity.isFinite)
        let s = SpringSolver.state(at: 0.25, params: bad)
        XCTAssertTrue(s.position.isFinite)
        XCTAssertTrue(s.velocity.isFinite)
    }

    func testCSSLinearStopsWithinErrorBudget() {
        let p = SpringParameters(duration: 0.46, bounce: 0.35)
        let result = SpringSolver.sampleCSSLinearStops(params: p, maxError: 0.008, maxStops: 24)
        XCTAssertGreaterThanOrEqual(result.stops.count, 4)
        XCTAssertLessThan(result.actualMaxError, 0.015)
        XCTAssertEqual(result.stops.first?.percent ?? -1, 0.0, accuracy: 0.001)
        XCTAssertEqual(result.stops.last?.percent ?? -1, 100.0, accuracy: 0.001)
    }

    func testNegativeTimeReturnsInitialState() {
        let p = SpringParameters.detentSnap
        let s = SpringSolver.state(at: -0.5, from: 0.2, velocity: 1.5, target: 1.0, params: p)
        XCTAssertEqual(s.position, 0.2, accuracy: 1e-12)
        XCTAssertEqual(s.velocity, 1.5, accuracy: 1e-12)
    }

    func testPerceptibleDetentCrossingsNotTailNoise() {
        let snap = SpringSolver.analyze(params: .detentSnap)
        XCTAssertGreaterThanOrEqual(snap.zeroCrossingTimes.count, 1)
        XCTAssertLessThanOrEqual(snap.zeroCrossingTimes.count, 4)

        let smooth = SpringSolver.analyze(params: .appleSmooth)
        XCTAssertEqual(smooth.zeroCrossingTimes.count, 0)
    }

    @MainActor
    func testSimulationReduceMotionAndInterruptCount() {
        let sim = SpringSimulation()
        sim.reduceMotion = true
        sim.fireFromOrigin(paramsA: .detentSnap, paramsB: .appleSmooth)
        XCTAssertFalse(sim.isAnimating)
        XCTAssertEqual(sim.positionA, 1.0, accuracy: 1e-9)

        sim.reduceMotion = false
        sim.reset(paramsA: .detentSnap, paramsB: .appleSmooth)
        sim.fireFromOrigin(paramsA: .detentSnap, paramsB: .appleSmooth)
        sim.stopTimer()
        sim.advance(dt: 0.14)
        let posBefore = sim.positionA
        let velBefore = sim.velocityA
        XCTAssertGreaterThan(posBefore, 0.1)
        XCTAssertLessThan(posBefore, 1.1)

        sim.interruptToggle(paramsA: .detentSnap, paramsB: .appleSmooth)
        sim.stopTimer()
        XCTAssertEqual(sim.interruptCount, 1)
        XCTAssertEqual(sim.target, 0.0, accuracy: 1e-9)
        XCTAssertEqual(sim.positionA, posBefore, accuracy: 1e-9)
        XCTAssertEqual(sim.velocityA, velBefore, accuracy: 1e-9)
    }

    @MainActor
    func testBenchViewModelUndoRedo() {
        let tmp = FileManager.default.temporaryDirectory.appendingPathComponent("undo-\(UUID().uuidString).json")
        defer { try? FileManager.default.removeItem(at: tmp) }
        let vm = BenchViewModel(library: LibraryStore(storageURL: tmp))
        vm.audioEnabled = false
        vm.hapticsEnabled = false
        let undo = UndoManager()
        undo.groupsByEvent = false
        vm.undoManager = undo

        let initialDur = vm.paramsA.duration
        undo.beginUndoGrouping()
        var next = vm.paramsA
        next.duration = 0.77
        vm.updateParamsA(next, registerUndo: true)
        undo.endUndoGrouping()
        XCTAssertEqual(vm.paramsA.duration, 0.77, accuracy: 1e-6)

        undo.undo()
        XCTAssertEqual(vm.paramsA.duration, initialDur, accuracy: 1e-6)

        undo.redo()
        XCTAssertEqual(vm.paramsA.duration, 0.77, accuracy: 1e-6)
    }
}
