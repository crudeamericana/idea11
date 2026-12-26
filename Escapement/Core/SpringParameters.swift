import Foundation

struct SpringParameters: Codable, Equatable, Hashable, Sendable {
    var duration: Double
    var bounce: Double
    var mass: Double
    var initialVelocity: Double

    static let durationRange: ClosedRange<Double> = 0.08...2.50
    static let bounceRange: ClosedRange<Double> = -0.60...0.85
    static let massRange: ClosedRange<Double> = 0.20...5.00
    static let velocityRange: ClosedRange<Double> = -12.0...12.0

    init(
        duration: Double = 0.42,
        bounce: Double = 0.28,
        mass: Double = 1.0,
        initialVelocity: Double = 0.0
    ) {
        self.duration = Self.clamp(duration, to: Self.durationRange)
        self.bounce = Self.clamp(bounce, to: Self.bounceRange)
        self.mass = Self.clamp(mass, to: Self.massRange)
        self.initialVelocity = Self.clamp(initialVelocity, to: Self.velocityRange)
    }

    var clamped: SpringParameters {
        SpringParameters(
            duration: duration,
            bounce: bounce,
            mass: mass,
            initialVelocity: initialVelocity
        )
    }

    /// Undamped angular frequency ω₀ in rad/s (matches SwiftUI Spring(duration:bounce:)).
    var omega: Double {
        (2.0 * Double.pi) / max(0.05, duration)
    }

    /// Damping ratio ζ (1 - bounce, floored safely above 0.05).
    var dampingRatio: Double {
        max(0.05, 1.0 - bounce)
    }

    /// Spring stiffness k = m * ω₀² (N/m).
    var stiffness: Double {
        mass * omega * omega
    }

    /// Viscous damping coefficient c = 2 * ζ * sqrt(k * m) (N·s/m).
    var damping: Double {
        2.0 * dampingRatio * sqrt(stiffness * mass)
    }

    var regimeDescription: String {
        let z = dampingRatio
        if z < 0.99 {
            return "underdamped"
        } else if z <= 1.01 {
            return "critically damped"
        } else {
            return "overdamped"
        }
    }

    static func fromPhysical(
        mass: Double,
        stiffness: Double,
        damping: Double,
        initialVelocity: Double = 0.0
    ) -> SpringParameters {
        let safeMass = clamp(mass, to: massRange)
        let safeStiffness = max(1.0, min(5000.0, stiffness))
        let safeDamping = max(0.1, min(500.0, damping))
        let wn = sqrt(safeStiffness / safeMass)
        let duration = (2.0 * Double.pi) / wn
        let zeta = safeDamping / (2.0 * sqrt(safeStiffness * safeMass))
        let bounce = 1.0 - zeta
        return SpringParameters(
            duration: duration,
            bounce: bounce,
            mass: safeMass,
            initialVelocity: initialVelocity
        )
    }

    static func clamp(_ value: Double, to range: ClosedRange<Double>) -> Double {
        guard value.isFinite else { return range.lowerBound }
        return min(range.upperBound, max(range.lowerBound, value))
    }

    static let detentSnap = SpringParameters(duration: 0.42, bounce: 0.28, mass: 1.0, initialVelocity: 0.0)
    static let appleSmooth = SpringParameters(duration: 0.50, bounce: 0.0, mass: 1.0, initialVelocity: 0.0)
}
