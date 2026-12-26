import Foundation

struct SpringState: Equatable, Sendable {
    let position: Double
    let velocity: Double
    let acceleration: Double
}

struct SpringSample: Identifiable, Equatable, Sendable {
    let id: Int
    let time: Double
    let position: Double
    let velocity: Double
}

struct SpringMetrics: Equatable, Sendable {
    let settlingTime: Double
    let peakOvershootPercent: Double
    let peakOvershootTime: Double
    let peakVelocity: Double
    let halfLifeDecay: Double
    let zeroCrossingTimes: [Double]
    let dampingRatio: Double
    let naturalFrequency: Double
    let stiffness: Double
    let damping: Double
}

struct CSSLinearStop: Equatable, Sendable {
    let value: Double
    let percent: Double
}

enum SpringSolver: Sendable {
    /// Closed-form solution of m*x'' + c*x' + k*(x - target) = 0 with arbitrary (x0, v0).
    static func state(
        at t: Double,
        from x0: Double = 0.0,
        velocity v0: Double = 0.0,
        target: Double = 1.0,
        params: SpringParameters
    ) -> SpringState {
        let safe = params.clamped
        let wn = safe.omega
        let z = safe.dampingRatio
        let k = safe.stiffness
        let c = safe.damping
        let m = safe.mass

        if t <= 0 {
            let acc = (-k * (x0 - target) - c * v0) / m
            return SpringState(position: x0, velocity: v0, acceleration: acc)
        }

        let disp0 = x0 - target
        let y: Double
        let dy: Double

        if z < 0.9999 {
            // Underdamped
            let s = sqrt(max(1e-12, 1.0 - z * z))
            let wd = wn * s
            let env = exp(-z * wn * t)
            let a = disp0
            let b = (v0 + z * wn * disp0) / wd
            let cosT = cos(wd * t)
            let sinT = sin(wd * t)
            y = env * (a * cosT + b * sinT)
            dy = env * ((b * wd - a * z * wn) * cosT - (a * wd + b * z * wn) * sinT)
        } else if abs(z - 1.0) <= 0.0001 {
            // Critically damped
            let env = exp(-wn * t)
            let a = disp0
            let b = v0 + wn * disp0
            y = env * (a + b * t)
            dy = env * (b - wn * (a + b * t))
        } else {
            // Overdamped
            let s = sqrt(max(1e-12, z * z - 1.0))
            let r1 = -wn * (z - s)
            let r2 = -wn * (z + s)
            let denom = r1 - r2
            let c1 = (v0 - r2 * disp0) / denom
            let c2 = disp0 - c1
            let e1 = exp(r1 * t)
            let e2 = exp(r2 * t)
            y = c1 * e1 + c2 * e2
            dy = c1 * r1 * e1 + c2 * r2 * e2
        }

        let pos = target + y
        let acc = (-k * y - c * dy) / m
        return SpringState(position: pos, velocity: dy, acceleration: acc)
    }

    static func sampleCurve(
        params: SpringParameters,
        from x0: Double = 0.0,
        target: Double = 1.0,
        horizon: Double = 1.2,
        steps: Int = 240
    ) -> [SpringSample] {
        let count = max(2, steps)
        let safeHorizon = max(0.05, horizon)
        let v0 = params.initialVelocity
        var out: [SpringSample] = []
        out.reserveCapacity(count + 1)
        for i in 0...count {
            let t = safeHorizon * Double(i) / Double(count)
            let st = state(at: t, from: x0, velocity: v0, target: target, params: params)
            out.append(SpringSample(id: i, time: t, position: st.position, velocity: st.velocity))
        }
        return out
    }

    static func analyze(params: SpringParameters) -> SpringMetrics {
        let safe = params.clamped
        let dt = 0.002
        let maxT = 4.0
        let sampleCount = Int(maxT / dt)
        let band = 0.01

        var lastOutsideTime = 0.0
        var maxPos = 0.0
        var peakTime = 0.0
        var maxVel = 0.0
        var crossings: [Double] = []
        var prevRel = -1.0

        for i in 1...sampleCount {
            let t = Double(i) * dt
            let st = state(at: t, from: 0.0, velocity: safe.initialVelocity, target: 1.0, params: safe)
            let rel = st.position - 1.0
            if abs(rel) > band || abs(st.velocity) > 0.02 {
                lastOutsideTime = t
            }
            if st.position > maxPos {
                maxPos = st.position
                peakTime = t
            }
            let av = abs(st.velocity)
            if av > maxVel {
                maxVel = av
            }
            if (prevRel < 0.0 && rel >= 0.0) || (prevRel > 0.0 && rel <= 0.0) {
                if abs(st.velocity) > 0.08 {
                    let frac = abs(prevRel) / max(1e-12, abs(prevRel - rel))
                    let crossT = (Double(i - 1) + frac) * dt
                    if crossings.last.map({ crossT - $0 > 0.015 }) ?? true {
                        crossings.append(crossT)
                    }
                }
            }
            prevRel = rel
        }

        let overshoot = max(0.0, (maxPos - 1.0) * 100.0)
        let decayRate = max(0.001, safe.dampingRatio * safe.omega)
        let halfLife = log(2.0) / decayRate

        return SpringMetrics(
            settlingTime: max(0.02, lastOutsideTime),
            peakOvershootPercent: overshoot,
            peakOvershootTime: overshoot > 0.05 ? peakTime : lastOutsideTime,
            peakVelocity: maxVel,
            halfLifeDecay: halfLife,
            zeroCrossingTimes: crossings,
            dampingRatio: safe.dampingRatio,
            naturalFrequency: safe.omega,
            stiffness: safe.stiffness,
            damping: safe.damping
        )
    }

    /// Adaptive polyline simplification producing CSS linear(...) stops within maxError.
    static func sampleCSSLinearStops(
        params: SpringParameters,
        maxError: Double = 0.006,
        maxStops: Int = 28
    ) -> (duration: Double, stops: [CSSLinearStop], actualMaxError: Double) {
        let metrics = analyze(params: params)
        let totalT = min(3.5, max(0.18, metrics.settlingTime * 1.08))
        let denseCount = 240
        var pts: [(Double, Double)] = []
        pts.reserveCapacity(denseCount + 1)
        for i in 0...denseCount {
            let u = Double(i) / Double(denseCount)
            let x = state(at: u * totalT, from: 0.0, velocity: params.initialVelocity, target: 1.0, params: params).position
            pts.append((u, x))
        }

        var keep = Set<Int>([0, denseCount])

        func subdivide(_ lo: Int, _ hi: Int) {
            guard hi - lo > 1, keep.count < maxStops else { return }
            let (u0, y0) = pts[lo]
            let (u1, y1) = pts[hi]
            let du = max(1e-12, u1 - u0)
            var worstIdx = -1
            var worstErr = 0.0
            for idx in (lo + 1)..<hi {
                let frac = (pts[idx].0 - u0) / du
                let interp = y0 + (y1 - y0) * frac
                let err = abs(pts[idx].1 - interp)
                if err > worstErr {
                    worstErr = err
                    worstIdx = idx
                }
            }
            if worstErr > maxError && worstIdx > lo {
                keep.insert(worstIdx)
                subdivide(lo, worstIdx)
                subdivide(worstIdx, hi)
            }
        }

        subdivide(0, denseCount)
        let sorted = keep.sorted()
        let stops = sorted.map { CSSLinearStop(value: pts[$0].1, percent: pts[$0].0 * 100.0) }

        // Measure actual max error against dense reference
        var actualErr = 0.0
        for sIdx in 0..<(sorted.count - 1) {
            let lo = sorted[sIdx]
            let hi = sorted[sIdx + 1]
            let du = max(1e-12, pts[hi].0 - pts[lo].0)
            for idx in lo...hi {
                let frac = (pts[idx].0 - pts[lo].0) / du
                let interp = pts[lo].1 + (pts[hi].1 - pts[lo].1) * frac
                actualErr = max(actualErr, abs(pts[idx].1 - interp))
            }
        }

        return (totalT, stops, actualErr)
    }

    static func recommendedHorizon(for params: SpringParameters) -> Double {
        let m = analyze(params: params)
        return min(2.8, max(0.85, ceil((m.settlingTime * 1.25) * 10.0) / 10.0))
    }
}
