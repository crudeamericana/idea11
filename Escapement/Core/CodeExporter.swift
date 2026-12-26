import Foundation

enum ExportFormat: String, CaseIterable, Identifiable, Sendable {
    case swiftUI = "SwiftUI"
    case appKit = "AppKit"
    case cssLinear = "CSS"
    case framer = "Framer"
    case aiSpec = "AI Spec"

    var id: String { rawValue }
}

enum CodeExporter: Sendable {
    static func export(
        format: ExportFormat,
        name: String,
        params: SpringParameters
    ) -> String {
        let p = params.clamped
        let m = SpringSolver.analyze(params: p)
        let dur = fmt(p.duration, 2)
        let bnc = fmt(p.bounce, 2)
        let mass = fmt(p.mass, 2)
        let k = fmt(p.stiffness, 1)
        let c = fmt(p.damping, 1)
        let vel = fmt(p.initialVelocity, 2)
        let settleMS = Int(round(m.settlingTime * 1000.0))
        let overshoot = fmt(m.peakOvershootPercent, 2)
        let zeta = fmt(m.dampingRatio, 3)

        switch format {
        case .swiftUI:
            if abs(p.mass - 1.0) < 0.01 && abs(p.initialVelocity) < 0.01 {
                return """
                // Escapement · \(name)
                let spring = Spring(
                  duration: \(dur),
                  bounce: \(bnc)
                )

                withAnimation(.spring(spring)) {
                  offset = target
                }
                // k=\(k)  c=\(c)  ζ=\(zeta)
                """
            } else {
                return """
                // Escapement · \(name)
                let spring = Spring(
                  mass: \(mass),
                  stiffness: \(k),
                  damping: \(c)
                )

                withAnimation(.spring(spring)) {
                  offset = target
                }
                // dur=\(dur)s  bnc=\(bnc)  v0=\(vel)
                """
            }

        case .appKit:
            return """
            // Escapement · \(name) (Core Animation)
            let anim = CASpringAnimation(keyPath: "position.x")
            anim.mass = \(mass)
            anim.stiffness = \(k)
            anim.damping = \(c)
            anim.initialVelocity = \(vel)
            anim.duration = anim.settlingDuration // ~\(settleMS)ms
            layer.add(anim, forKey: "escapement.move")
            """

        case .cssLinear:
            let sampled = SpringSolver.sampleCSSLinearStops(params: p, maxError: 0.008, maxStops: 22)
            let stopLines = sampled.stops.enumerated().map { idx, stop -> String in
                let val = fmt(stop.value, 3)
                let pct = fmt(stop.percent, 1)
                let sep = idx < sampled.stops.count - 1 ? "," : ""
                if idx == 0 || idx == sampled.stops.count - 1 {
                    return "  \(val)\(sep)"
                }
                return "  \(val) \(pct)%\(sep)"
            }.joined(separator: "\n")
            let ms = Int(round(sampled.duration * 1000.0))
            let errPct = fmt(sampled.actualMaxError * 100.0, 2)
            return """
            /* Escapement · \(name) (max err \(errPct)%) */
            .motion {
              --spring: linear(
            \(stopLines)
              );
              transition: transform \(ms)ms var(--spring);
            }
            """

        case .framer:
            return """
            // Escapement · \(name) (Framer Motion)
            const transition = {
              type: "spring",
              stiffness: \(k),
              damping: \(c),
              mass: \(mass),
              velocity: \(vel),
            };
            // ζ=\(zeta) · settle \(settleMS)ms · +\(overshoot)%
            """

        case .aiSpec:
            return """
            # Motion Spec: \(name)
            - SwiftUI: Spring(duration: \(dur), bounce: \(bnc))
            - SI: m=\(mass)kg k=\(k)N/m c=\(c)N·s/m ζ=\(zeta)
            - Behavior: \(p.regimeDescription), \(settleMS)ms settle, +\(overshoot)% overshoot
            - Interrupt: retarget mid-flight preserving instantaneous velocity
            - Reduce Motion: crossfade 120ms easeOut; no travel
            """
        }
    }

    private static func fmt(_ value: Double, _ digits: Int) -> String {
        String(format: "%.\(digits)f", value)
    }
}
