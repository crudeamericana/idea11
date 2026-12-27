import { derivePhysical } from './spring.js';

/**
 * Closed-form solution of m*x'' + c*x' + k*(x - target) = 0 with arbitrary (x0, v0).
 * Exact parity with Swift SpringSolver across underdamped, critical, and overdamped regimes.
 */
export function solveSpringState(
  t,
  { x0 = 0.0, v0 = 0.0, target = 1.0, params } = {}
) {
  const safe = derivePhysical(params);
  const wn = safe.omega;
  const z = safe.dampingRatio;
  const k = safe.stiffness;
  const c = safe.damping;
  const m = safe.mass;

  if (!Number.isFinite(t) || t <= 0) {
    const acc = (-k * (x0 - target) - c * v0) / m;
    return { position: x0, velocity: v0, acceleration: acc };
  }

  const disp0 = x0 - target;
  let y;
  let dy;

  if (z < 0.9999) {
    // Underdamped
    const s = Math.sqrt(Math.max(1e-12, 1.0 - z * z));
    const wd = wn * s;
    const env = Math.exp(-z * wn * t);
    const a = disp0;
    const b = (v0 + z * wn * disp0) / wd;
    const cosT = Math.cos(wd * t);
    const sinT = Math.sin(wd * t);
    y = env * (a * cosT + b * sinT);
    dy = env * ((b * wd - a * z * wn) * cosT - (a * wd + b * z * wn) * sinT);
  } else if (Math.abs(z - 1.0) <= 0.0001) {
    // Critically damped
    const env = Math.exp(-wn * t);
    const a = disp0;
    const b = v0 + wn * disp0;
    y = env * (a + b * t);
    dy = env * (b - wn * (a + b * t));
  } else {
    // Overdamped
    const s = Math.sqrt(Math.max(1e-12, z * z - 1.0));
    const r1 = -wn * (z - s);
    const r2 = -wn * (z + s);
    const denom = r1 - r2;
    const c1 = (v0 - r2 * disp0) / denom;
    const c2 = disp0 - c1;
    const e1 = Math.exp(r1 * t);
    const e2 = Math.exp(r2 * t);
    y = c1 * e1 + c2 * e2;
    dy = c1 * r1 * e1 + c2 * r2 * e2;
  }

  const position = target + y;
  const acceleration = (-k * y - c * dy) / m;
  return { position, velocity: dy, acceleration };
}

export function sampleCurve(
  params,
  { x0 = 0.0, target = 1.0, horizon = 1.2, steps = 240 } = {}
) {
  const count = Math.max(2, Math.round(steps));
  const safeHorizon = Math.max(0.05, horizon);
  const safe = derivePhysical(params);
  const v0 = safe.initialVelocity;
  const out = new Array(count + 1);
  for (let i = 0; i <= count; i++) {
    const t = (safeHorizon * i) / count;
    const st = solveSpringState(t, { x0, v0, target, params: safe });
    out[i] = { id: i, time: t, position: st.position, velocity: st.velocity };
  }
  return out;
}

export function analyzeSpring(params) {
  const safe = derivePhysical(params);
  const dt = 0.002;
  const maxT = 6.0;
  const sampleCount = Math.floor(maxT / dt);
  const band = 0.01;

  let lastOutsideTime = 0.0;
  let maxPos = 0.0;
  let peakTime = 0.0;
  let maxVel = 0.0;
  const zeroCrossingTimes = [];
  let prevRel = -1.0;

  for (let i = 1; i <= sampleCount; i++) {
    const t = i * dt;
    const st = solveSpringState(t, {
      x0: 0.0,
      v0: safe.initialVelocity,
      target: 1.0,
      params: safe,
    });
    const rel = st.position - 1.0;
    if (Math.abs(rel) > band || Math.abs(st.velocity) > 0.02) {
      lastOutsideTime = t;
    }
    if (st.position > maxPos) {
      maxPos = st.position;
      peakTime = t;
    }
    const av = Math.abs(st.velocity);
    if (av > maxVel) {
      maxVel = av;
    }
    if ((prevRel < 0.0 && rel >= 0.0) || (prevRel > 0.0 && rel <= 0.0)) {
      if (Math.abs(st.velocity) > 0.08) {
        const frac = Math.abs(prevRel) / Math.max(1e-12, Math.abs(prevRel - rel));
        const crossT = (i - 1 + frac) * dt;
        const last = zeroCrossingTimes[zeroCrossingTimes.length - 1];
        if (last === undefined || crossT - last > 0.015) {
          zeroCrossingTimes.push(crossT);
        }
      }
    }
    prevRel = rel;
  }

  const peakOvershootPercent = Math.max(0.0, (maxPos - 1.0) * 100.0);
  // Overdamped systems decay according to their slower eigenvalue |r1|, not ζ*ω₀
  let decayRate = Math.max(0.001, safe.dampingRatio * safe.omega);
  if (safe.dampingRatio > 1.0001) {
    const s = Math.sqrt(Math.max(1e-12, safe.dampingRatio * safe.dampingRatio - 1.0));
    decayRate = Math.max(0.001, safe.omega * (safe.dampingRatio - s));
  }
  const halfLifeDecay = Math.log(2.0) / decayRate;

  return {
    settlingTime: Math.max(0.02, lastOutsideTime),
    peakOvershootPercent,
    peakOvershootTime: peakOvershootPercent > 0.05 ? peakTime : lastOutsideTime,
    peakVelocity: maxVel,
    halfLifeDecay,
    zeroCrossingTimes,
    dampingRatio: safe.dampingRatio,
    naturalFrequency: safe.omega,
    stiffness: safe.stiffness,
    damping: safe.damping,
  };
}

/**
 * Adaptive best-first polyline simplification producing CSS linear(...) stops within maxError.
 */
export function sampleCSSLinearStops(params, maxError = 0.006, maxStops = 28) {
  const safe = derivePhysical(params);
  const metrics = analyzeSpring(safe);
  const duration = Math.min(4.5, Math.max(0.18, metrics.settlingTime * 1.08));
  const denseCount = 240;
  const pts = new Array(denseCount + 1);

  for (let i = 0; i <= denseCount; i++) {
    const u = i / denseCount;
    const x = solveSpringState(u * duration, {
      x0: 0.0,
      v0: safe.initialVelocity,
      target: 1.0,
      params: safe,
    }).position;
    pts[i] = [u, x];
  }

  const keep = [0, denseCount];
  const worstOfSegment = (lo, hi) => {
    const [u0, y0] = pts[lo];
    const [u1, y1] = pts[hi];
    const du = Math.max(1e-12, u1 - u0);
    let worstIdx = -1;
    let worstErr = 0.0;
    for (let idx = lo + 1; idx < hi; idx++) {
      const frac = (pts[idx][0] - u0) / du;
      const interp = y0 + (y1 - y0) * frac;
      const err = Math.abs(pts[idx][1] - interp);
      if (err > worstErr) {
        worstErr = err;
        worstIdx = idx;
      }
    }
    return { worstIdx, worstErr };
  };

  while (keep.length < maxStops) {
    let bestSeg = -1;
    let bestSplit = -1;
    let bestErr = maxError;
    for (let sIdx = 0; sIdx < keep.length - 1; sIdx++) {
      const lo = keep[sIdx];
      const hi = keep[sIdx + 1];
      if (hi - lo <= 1) continue;
      const { worstIdx, worstErr } = worstOfSegment(lo, hi);
      if (worstErr > bestErr && worstIdx > lo) {
        bestErr = worstErr;
        bestSplit = worstIdx;
        bestSeg = sIdx;
      }
    }
    if (bestSeg < 0) break;
    keep.splice(bestSeg + 1, 0, bestSplit);
  }

  const sorted = keep;
  const stops = sorted.map((idx) => ({
    value: pts[idx][1],
    percent: pts[idx][0] * 100.0,
  }));

  let actualMaxError = 0.0;
  for (let sIdx = 0; sIdx < sorted.length - 1; sIdx++) {
    const lo = sorted[sIdx];
    const hi = sorted[sIdx + 1];
    const du = Math.max(1e-12, pts[hi][0] - pts[lo][0]);
    for (let idx = lo; idx <= hi; idx++) {
      const frac = (pts[idx][0] - pts[lo][0]) / du;
      const interp = pts[lo][1] + (pts[hi][1] - pts[lo][1]) * frac;
      actualMaxError = Math.max(actualMaxError, Math.abs(pts[idx][1] - interp));
    }
  }

  return { duration, stops, actualMaxError };
}

export function recommendedHorizon(params) {
  const m = analyzeSpring(params);
  return Math.min(2.8, Math.max(0.85, Math.ceil(m.settlingTime * 1.25 * 10.0) / 10.0));
}
