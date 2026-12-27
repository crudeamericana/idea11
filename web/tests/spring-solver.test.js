import test from 'node:test';
import assert from 'node:assert/strict';
import {
  DEFAULT_SPRING_A,
  clampParams,
  derivePhysical,
  fromPhysical,
  getRegimeDescription,
} from '../public/js/core/spring.js';
import {
  solveSpringState,
  analyzeSpring,
  sampleCSSLinearStops,
  recommendedHorizon,
} from '../public/js/core/solver.js';
import { SpringSimulation } from '../public/js/core/simulation.js';

test('all three damping regimes behave analytically and settle at target', () => {
  const cases = [
    { name: 'underdamped', params: { duration: 0.42, bounce: 0.28, mass: 1.0, initialVelocity: 0.0 } },
    { name: 'critically damped', params: { duration: 0.5, bounce: 0.0, mass: 1.0, initialVelocity: 0.0 } },
    { name: 'overdamped', params: { duration: 0.75, bounce: -0.35, mass: 1.5, initialVelocity: 0.0 } },
  ];

  for (const tc of cases) {
    assert.equal(getRegimeDescription(tc.params), tc.name);
    const start = solveSpringState(0, { x0: 0, v0: 0, target: 1, params: tc.params });
    assert.equal(start.position, 0);
    assert.equal(start.velocity, 0);

    const end = solveSpringState(5.0, { x0: 0, v0: 0, target: 1, params: tc.params });
    assert.ok(Math.abs(end.position - 1.0) < 0.001, `${tc.name} failed to settle: ${end.position}`);
    assert.ok(Math.abs(end.velocity) < 0.005, `${tc.name} velocity not settled: ${end.velocity}`);
  }
});

test('underdamped spring overshoots while critical and overdamped do not', () => {
  const under = analyzeSpring({ duration: 0.42, bounce: 0.28 });
  const crit = analyzeSpring({ duration: 0.5, bounce: 0.0 });
  const over = analyzeSpring({ duration: 0.64, bounce: -0.25, mass: 1.2 });

  assert.ok(under.peakOvershootPercent > 3.0 && under.peakOvershootPercent < 6.0);
  assert.ok(crit.peakOvershootPercent < 0.05);
  assert.ok(over.peakOvershootPercent < 0.05);
  assert.equal(under.zeroCrossingTimes.length, 1);
});

test('perceptual <-> physical round-trip preserves omega, zeta, and mass', () => {
  const orig = derivePhysical({ duration: 0.46, bounce: 0.31, mass: 1.4, initialVelocity: 2.0 });
  const back = derivePhysical(
    fromPhysical({
      mass: orig.mass,
      stiffness: orig.stiffness,
      damping: orig.damping,
      initialVelocity: orig.initialVelocity,
    })
  );
  assert.ok(Math.abs(orig.duration - back.duration) < 0.001);
  assert.ok(Math.abs(orig.bounce - back.bounce) < 0.001);
  assert.ok(Math.abs(orig.mass - back.mass) < 0.001);
  assert.ok(Math.abs(orig.initialVelocity - back.initialVelocity) < 0.001);
});

test('extreme and NaN inputs clamp safely without producing NaN or Infinity', () => {
  const clamped = clampParams({
    duration: Number.NaN,
    bounce: 999,
    mass: -50,
    initialVelocity: Number.POSITIVE_INFINITY,
  });
  assert.equal(clamped.duration, 0.08);
  assert.equal(clamped.bounce, 0.85);
  assert.equal(clamped.mass, 0.2);
  assert.equal(clamped.initialVelocity, -12.0);

  const st = solveSpringState(0.25, { x0: 0, v0: 0, target: 1, params: clamped });
  assert.ok(Number.isFinite(st.position) && Number.isFinite(st.velocity) && Number.isFinite(st.acceleration));
});

test('CSS linear() adaptive simplification stays within error budget', () => {
  const res = sampleCSSLinearStops(DEFAULT_SPRING_A, 0.008, 22);
  assert.ok(res.stops.length >= 4 && res.stops.length <= 22);
  assert.ok(res.actualMaxError <= 0.015, `Unexpected error: ${res.actualMaxError}`);
  assert.equal(res.stops[0].percent, 0);
  assert.equal(Math.round(res.stops[res.stops.length - 1].percent), 100);
});

test('200 rapid mid-flight interrupts preserve exact C1 position and velocity continuity', () => {
  let crossings = 0;
  let settledCount = 0;
  const sim = new SpringSimulation({
    paramsA: DEFAULT_SPRING_A,
    onCrossing: () => {
      crossings += 1;
    },
    onSettle: () => {
      settledCount += 1;
    },
  });

  sim.fireFromOrigin(1.0);
  for (let i = 0; i < 200; i++) {
    sim.advance(0.016);
    const beforeX = sim.springA.x;
    const beforeV = sim.springA.v;
    sim.interruptTo(i % 2 === 0 ? 0.0 : 1.0);
    assert.ok(Math.abs(sim.springA.x - beforeX) < 1e-12, 'position jumped on interrupt');
    assert.ok(Math.abs(sim.springA.v - beforeV) < 1e-12, 'velocity jumped on interrupt');
    assert.ok(Number.isFinite(sim.springA.x) && Number.isFinite(sim.springA.v));
  }

  assert.ok(sim.interruptCount === 200);

  // Let settle naturally and verify auto-sleep (0% idle CPU loop condition)
  let steps = 0;
  while (sim.advance(0.016) && steps < 400) steps++;
  assert.equal(sim.isRunning, false);
  assert.ok(settledCount >= 1);
  assert.ok(crossings >= 0);
  assert.ok(Math.abs(sim.springA.x - sim.springA.target) < 0.002);
  assert.ok(recommendedHorizon(DEFAULT_SPRING_A) >= 0.85);
});

test('drag-and-fling syncs A and B in lockstep, injects live velocity, and scrubTo clears phase trail', () => {
  const events = [];
  const sim = new SpringSimulation({
    paramsA: DEFAULT_SPRING_A,
    onTrigger: () => events.push('trigger'),
    onInterrupt: () => events.push('interrupt'),
    onCrossing: ({ isB }) => events.push(isB ? 'crossB' : 'crossA'),
  });
  sim.beginDrag(0.2);
  assert.equal(sim.springA.x, 0.2);
  assert.equal(sim.springB.x, 0.2);
  sim.updateDrag(0.35, 0.016);
  sim.updateDrag(0.55, 0.016);
  assert.equal(sim.springB.x, sim.springA.x);
  assert.equal(sim.springB.v, sim.springA.v);
  assert.ok(sim.dragVelocity > 1.0);
  sim.endDragFling(0.55);
  assert.equal(sim.isRunning, true);
  assert.ok(sim.springA.v0 > 1.0);
  assert.equal(sim.springA.target, 1.0);
  assert.ok(events.includes('trigger'));

  sim.advance(0.016);
  sim.interruptTo(0.0);
  assert.ok(events.includes('interrupt'));

  sim.scrubTo(0.25);
  assert.equal(sim.isRunning, false);
  assert.equal(sim.phaseTrailA.length, 0);
});
