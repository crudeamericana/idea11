export const SPRING_RANGES = Object.freeze({
  duration: Object.freeze([0.08, 2.5]),
  bounce: Object.freeze([-0.6, 0.85]),
  mass: Object.freeze([0.2, 5.0]),
  initialVelocity: Object.freeze([-12.0, 12.0]),
  stiffness: Object.freeze([1.0, 5000.0]),
  damping: Object.freeze([0.1, 500.0]),
});

export function clamp(value, [min, max]) {
  const num = Number(value);
  if (!Number.isFinite(num)) return min;
  return Math.min(max, Math.max(min, num));
}

export function clampParams(params = {}) {
  return {
    duration: clamp(params.duration ?? 0.42, SPRING_RANGES.duration),
    bounce: clamp(params.bounce ?? 0.28, SPRING_RANGES.bounce),
    mass: clamp(params.mass ?? 1.0, SPRING_RANGES.mass),
    initialVelocity: clamp(params.initialVelocity ?? 0.0, SPRING_RANGES.initialVelocity),
  };
}

export function createSpringParams(input = {}) {
  return clampParams(input);
}

/** Undamped angular frequency ω₀ in rad/s (matches SwiftUI Spring(duration:bounce:)). */
export function getOmega(params) {
  const p = clampParams(params);
  return (2.0 * Math.PI) / Math.max(0.05, p.duration);
}

/** Damping ratio ζ (1 - bounce, floored safely above 0.05). */
export function getDampingRatio(params) {
  const p = clampParams(params);
  return Math.max(0.05, 1.0 - p.bounce);
}

/** Spring stiffness k = m * ω₀² (N/m). */
export function getStiffness(params) {
  const p = clampParams(params);
  const w = getOmega(p);
  return p.mass * w * w;
}

/** Viscous damping coefficient c = 2 * ζ * sqrt(k * m) (N·s/m). */
export function getDamping(params) {
  const p = clampParams(params);
  const k = getStiffness(p);
  const z = getDampingRatio(p);
  return 2.0 * z * Math.sqrt(k * p.mass);
}

export function getRegimeDescription(params) {
  const z = getDampingRatio(params);
  if (z < 0.99) return 'underdamped';
  if (z <= 1.01) return 'critically damped';
  return 'overdamped';
}

export function derivePhysical(params) {
  const p = clampParams(params);
  const omega = getOmega(p);
  const dampingRatio = getDampingRatio(p);
  const stiffness = p.mass * omega * omega;
  const damping = 2.0 * dampingRatio * Math.sqrt(stiffness * p.mass);
  const regime =
    dampingRatio < 0.99
      ? 'underdamped'
      : dampingRatio <= 1.01
        ? 'critically damped'
        : 'overdamped';
  return { ...p, omega, dampingRatio, stiffness, damping, regime };
}

export function fromPhysical({
  mass = 1.0,
  stiffness = 223.8,
  damping = 21.5,
  initialVelocity = 0.0,
} = {}) {
  const safeMass = clamp(mass, SPRING_RANGES.mass);
  const safeStiffness = clamp(stiffness, SPRING_RANGES.stiffness);
  const safeDamping = clamp(damping, SPRING_RANGES.damping);
  const wn = Math.sqrt(safeStiffness / safeMass);
  const duration = (2.0 * Math.PI) / wn;
  const zeta = safeDamping / (2.0 * Math.sqrt(safeStiffness * safeMass));
  const bounce = 1.0 - zeta;
  return clampParams({
    duration,
    bounce,
    mass: safeMass,
    initialVelocity,
  });
}

export const DEFAULT_SPRING_A = Object.freeze({
  duration: 0.42,
  bounce: 0.28,
  mass: 1.0,
  initialVelocity: 0.0,
});

export const DEFAULT_SPRING_B = Object.freeze({
  duration: 0.5,
  bounce: 0.0,
  mass: 1.0,
  initialVelocity: 0.0,
});
