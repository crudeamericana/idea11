import Foundation
import Observation

@MainActor
@Observable
final class SpringSimulation {
    private(set) var positionA: Double = 1.0
    private(set) var velocityA: Double = 0.0
    private(set) var positionB: Double = 1.0
    private(set) var velocityB: Double = 0.0
    private(set) var target: Double = 1.0
    private(set) var elapsedTime: Double = 0.42
    private(set) var isAnimating: Bool = false
    private(set) var interruptCount: Int = 0
    private(set) var crossingCount: Int = 0
    private(set) var isScrubbing: Bool = false
    var playbackSpeed: Double = 1.0
    var reduceMotion: Bool = false

    // Active segment anchor for exact C¹ continuous interruption
    private var startXA: Double = 0.0
    private var startVA: Double = 0.0
    private var startXB: Double = 0.0
    private var startVB: Double = 0.0
    private var activeParamsA: SpringParameters = .detentSnap
    private var activeParamsB: SpringParameters = .appleSmooth
    private var lastTickDate: Date?
    private var timer: Timer?
    private var prevRelA: Double = 0.0

    var onTargetCrossing: ((Double) -> Void)?
    var onSettle: (() -> Void)?

    private(set) var phaseTrailA: [SpringSample] = []

    init() {
        refreshStaticPose(paramsA: .detentSnap, paramsB: .appleSmooth)
    }

    func refreshStaticPose(paramsA: SpringParameters, paramsB: SpringParameters) {
        guard !isAnimating else { return }
        activeParamsA = paramsA
        activeParamsB = paramsB
        let t = min(0.24, SpringSolver.recommendedHorizon(for: paramsA) * 0.24)
        let stA = SpringSolver.state(at: t, from: 0.0, velocity: paramsA.initialVelocity, target: 1.0, params: paramsA)
        let stB = SpringSolver.state(at: t, from: 0.0, velocity: paramsB.initialVelocity, target: 1.0, params: paramsB)
        target = 1.0
        elapsedTime = t
        positionA = stA.position
        velocityA = stA.velocity
        positionB = stB.position
        velocityB = stB.velocity
        startXA = 0.0
        startVA = paramsA.initialVelocity
        startXB = 0.0
        startVB = paramsB.initialVelocity
    }

    func fireFromOrigin(paramsA: SpringParameters, paramsB: SpringParameters) {
        stopTimer()
        activeParamsA = paramsA
        activeParamsB = paramsB
        target = 1.0
        startXA = 0.0
        startVA = paramsA.initialVelocity
        startXB = 0.0
        startVB = paramsB.initialVelocity
        positionA = 0.0
        velocityA = startVA
        positionB = 0.0
        velocityB = startVB
        elapsedTime = 0.0
        interruptCount = 0
        crossingCount = 0
        isScrubbing = false
        prevRelA = -1.0
        phaseTrailA = [SpringSample(id: 0, time: 0, position: 0, velocity: startVA)]

        if reduceMotion {
            positionA = target
            velocityA = 0
            positionB = target
            velocityB = 0
            isAnimating = false
            return
        }

        beginAnimationLoop()
    }

    /// Reverses target mid-flight while preserving instantaneous position AND velocity.
    func interruptToggle(paramsA: SpringParameters, paramsB: SpringParameters) {
        let nextTarget: Double = (target > 0.5) ? 0.0 : 1.0
        retarget(to: nextTarget, paramsA: paramsA, paramsB: paramsB)
    }

    func retarget(
        to newTarget: Double,
        injectedVelocityA: Double? = nil,
        paramsA: SpringParameters,
        paramsB: SpringParameters
    ) {
        let clampedTarget = min(1.15, max(-0.15, newTarget))
        let wasMoving = isAnimating
        if wasMoving {
            interruptCount += 1
        }
        activeParamsA = paramsA
        activeParamsB = paramsB

        let currentPosA = positionA
        let currentVelA = injectedVelocityA ?? (wasMoving ? velocityA : paramsA.initialVelocity)
        let currentPosB = positionB
        let currentVelB = wasMoving ? velocityB : paramsB.initialVelocity

        startXA = currentPosA
        startVA = currentVelA
        startXB = currentPosB
        startVB = currentVelB
        target = clampedTarget
        elapsedTime = 0.0
        isScrubbing = false
        prevRelA = currentPosA - clampedTarget

        if reduceMotion {
            stopTimer()
            positionA = clampedTarget
            velocityA = 0
            positionB = clampedTarget
            velocityB = 0
            isAnimating = false
            onSettle?()
            return
        }

        if phaseTrailA.count > 260 {
            phaseTrailA.removeFirst(phaseTrailA.count - 120)
        }
        beginAnimationLoop()
    }

    func scrub(to time: Double, paramsA: SpringParameters, paramsB: SpringParameters) {
        stopTimer()
        isAnimating = false
        isScrubbing = true
        interruptCount = 0
        phaseTrailA.removeAll()
        activeParamsA = paramsA
        activeParamsB = paramsB
        let horizon = SpringSolver.recommendedHorizon(for: paramsA)
        let clampedT = max(0.0, min(horizon, time))
        elapsedTime = clampedT
        startXA = 0.0
        startVA = paramsA.initialVelocity
        startXB = 0.0
        startVB = paramsB.initialVelocity
        target = 1.0
        let stA = SpringSolver.state(at: clampedT, from: 0.0, velocity: startVA, target: 1.0, params: paramsA)
        let stB = SpringSolver.state(at: clampedT, from: 0.0, velocity: startVB, target: 1.0, params: paramsB)
        positionA = stA.position
        velocityA = stA.velocity
        positionB = stB.position
        velocityB = stB.velocity
    }

    func stepFrame(deltaFrames: Int, fps: Double = 60.0, paramsA: SpringParameters, paramsB: SpringParameters) {
        let dt = Double(deltaFrames) / fps
        scrub(to: elapsedTime + dt, paramsA: paramsA, paramsB: paramsB)
    }

    func setManualDrag(position: Double, paramsA: SpringParameters, paramsB: SpringParameters) {
        stopTimer()
        isAnimating = false
        isScrubbing = true
        activeParamsA = paramsA
        activeParamsB = paramsB
        positionA = min(1.25, max(-0.20, position))
        velocityA = 0
        positionB = positionA
        velocityB = 0
    }

    func cyclePlaybackSpeed() {
        switch playbackSpeed {
        case 1.0: playbackSpeed = 0.25
        case 0.25: playbackSpeed = 0.1
        default: playbackSpeed = 1.0
        }
    }

    func pause() {
        isAnimating = false
        stopTimer()
    }

    func reset(paramsA: SpringParameters, paramsB: SpringParameters) {
        stopTimer()
        isAnimating = false
        isScrubbing = false
        interruptCount = 0
        crossingCount = 0
        phaseTrailA.removeAll()
        refreshStaticPose(paramsA: paramsA, paramsB: paramsB)
    }

    /// Deterministic advance used by QA frame-sequence capture & tests. Substeps cleanly for curved phase trails.
    func advance(dt: Double) {
        guard isAnimating else { return }
        let total = max(0.0, dt * playbackSpeed)
        let steps = max(1, Int(ceil(total / (1.0 / 120.0))))
        let stepDt = total / Double(steps)
        for _ in 0..<steps {
            guard isAnimating else { break }
            elapsedTime += stepDt
            evaluateStep()
        }
    }

    var normalizedEnergy: Double {
        let dx = positionA - target
        let ke = 0.5 * velocityA * velocityA / max(1.0, activeParamsA.stiffness)
        let pe = 0.5 * dx * dx
        return min(1.0, sqrt(max(0.0, (ke + pe) * 2.4)))
    }

    var speedLabel: String {
        if abs(playbackSpeed - 1.0) < 0.01 { return "1×" }
        if abs(playbackSpeed - 0.25) < 0.01 { return "0.25×" }
        return "0.1×"
    }

    private func beginAnimationLoop() {
        isAnimating = true
        lastTickDate = Date()
        guard timer == nil else { return }
        let newTimer = Timer(timeInterval: 1.0 / 120.0, repeats: true) { [weak self] _ in
            Task { @MainActor [weak self] in
                guard let self, self.isAnimating else { return }
                let now = Date()
                let rawDt = min(0.05, now.timeIntervalSince(self.lastTickDate ?? now))
                self.lastTickDate = now
                self.elapsedTime += rawDt * self.playbackSpeed
                self.evaluateStep()
            }
        }
        RunLoop.main.add(newTimer, forMode: .common)
        self.timer = newTimer
    }

    private func evaluateStep() {
        let stA = SpringSolver.state(at: elapsedTime, from: startXA, velocity: startVA, target: target, params: activeParamsA)
        let stB = SpringSolver.state(at: elapsedTime, from: startXB, velocity: startVB, target: target, params: activeParamsB)

        positionA = stA.position
        velocityA = stA.velocity
        positionB = stB.position
        velocityB = stB.velocity

        let relA = stA.position - target
        if (prevRelA < 0.0 && relA >= 0.0) || (prevRelA > 0.0 && relA <= 0.0) {
            crossingCount += 1
            onTargetCrossing?(stA.velocity)
        }
        prevRelA = relA

        phaseTrailA.append(SpringSample(id: phaseTrailA.count, time: elapsedTime, position: stA.position, velocity: stA.velocity))
        if phaseTrailA.count > 260 {
            phaseTrailA.removeFirst()
        }

        let settledA = abs(stA.position - target) < 0.0005 && abs(stA.velocity) < 0.0025
        let settledB = abs(stB.position - target) < 0.0005 && abs(stB.velocity) < 0.0025
        if elapsedTime > 0.04 && settledA && settledB {
            positionA = target
            velocityA = 0
            positionB = target
            velocityB = 0
            isAnimating = false
            stopTimer()
            onSettle?()
        }
    }

    func stopTimer() {
        timer?.invalidate()
        timer = nil
        lastTickDate = nil
    }
}
