import { clampParams, DEFAULT_SPRING_A, DEFAULT_SPRING_B, getStiffness } from './spring.js';
import { solveSpringState, recommendedHorizon } from './solver.js';

const MAX_TRAIL_POINTS = 180;
const FRAME_DURATION = 1 / 60;
const MAX_SUBSTEP = 1 / 120;

export class SpringSimulation {
  constructor({
    paramsA = DEFAULT_SPRING_A,
    paramsB = DEFAULT_SPRING_B,
    onTrigger = null,
    onInterrupt = null,
    onCrossing = null,
    onSettleA = null,
    onSettleB = null,
    onSettle = null,
    reduceMotion = false,
  } = {}) {
    this.paramsA = clampParams(paramsA);
    this.paramsB = clampParams(paramsB);
    this.onTrigger = onTrigger;
    this.onInterrupt = onInterrupt;
    this.onCrossing = onCrossing;
    this.onSettleA = onSettleA;
    this.onSettleB = onSettleB;
    this.onSettle = onSettle;
    this.reduceMotion = reduceMotion;

    this.playbackSpeed = 1.0;
    this.isRunning = false;
    this.isDragging = false;
    this.horizon = recommendedHorizon(this.paramsA);
    this.scrubTime = 0.0;
    this.interruptCount = 0;
    this.crossingCountA = 0;
    this.crossingCountB = 0;

    this.springA = {
      x: 0.0,
      v: 0.0,
      x0: 0.0,
      v0: 0.0,
      target: 0.0,
      elapsed: 0.0,
      settled: true,
    };
    this.springB = {
      x: 0.0,
      v: 0.0,
      x0: 0.0,
      v0: 0.0,
      target: 0.0,
      elapsed: 0.0,
      settled: true,
    };

    // Each point: { x, v, interrupted }
    this.phaseTrailA = [];
    this.lastDragX = 0.0;
    this.dragVelocity = 0.0;
  }

  setParamsA(params) {
    this.paramsA = clampParams(params);
    this.horizon = recommendedHorizon(this.paramsA);
  }

  setParamsB(params) {
    this.paramsB = clampParams(params);
  }

  setReduceMotion(enabled) {
    this.reduceMotion = Boolean(enabled);
    if (this.reduceMotion && this.isRunning) {
      this._snapBothToTarget();
    }
  }

  fireFromOrigin(target = 1.0, { silent = false } = {}) {
    this.phaseTrailA = [];
    this.interruptCount = 0;
    this.crossingCountA = 0;
    this.crossingCountB = 0;
    this.scrubTime = 0.0;
    this.isDragging = false;

    const v0 = this.paramsA.initialVelocity;
    const v0B = this.paramsB.initialVelocity;

    this.springA = {
      x: 0.0,
      v: v0,
      x0: 0.0,
      v0,
      target,
      elapsed: 0.0,
      settled: false,
    };
    this.springB = {
      x: 0.0,
      v: v0B,
      x0: 0.0,
      v0: v0B,
      target,
      elapsed: 0.0,
      settled: false,
    };

    if (this.reduceMotion) {
      this._snapBothToTarget();
      return;
    }

    this._pushTrail(0.0, v0, false);
    this.isRunning = true;
    if (!silent && this.onTrigger) {
      this.onTrigger({
        stiffness: getStiffness(this.paramsA),
        mass: this.paramsA.mass,
        direction: target >= 0 ? 1 : -1,
      });
    }
  }

  /**
   * Toggle between origin (0) and target (1), preserving live (x, v) mid-flight for exact C¹ continuity.
   */
  fireToggle() {
    const nextTarget = this.springA.target > 0.5 ? 0.0 : 1.0;
    if (this.springA.settled && !this.isRunning && Math.abs(this.springA.x - this.springA.target) < 0.01) {
      const startX = this.springA.target;
      const dir = nextTarget > startX ? 1 : -1;
      const v0A = this.paramsA.initialVelocity * dir;
      const v0B = this.paramsB.initialVelocity * dir;
      this.phaseTrailA = [];
      this.interruptCount = 0;
      this.crossingCountA = 0;
      this.crossingCountB = 0;
      this.scrubTime = 0.0;
      this.springA = {
        x: startX,
        v: v0A,
        x0: startX,
        v0: v0A,
        target: nextTarget,
        elapsed: 0.0,
        settled: false,
      };
      this.springB = {
        x: startX,
        v: v0B,
        x0: startX,
        v0: v0B,
        target: nextTarget,
        elapsed: 0.0,
        settled: false,
      };
      if (this.reduceMotion) {
        this._snapBothToTarget();
        return;
      }
      this._pushTrail(startX, v0A, false);
      this.isRunning = true;
      if (this.onTrigger) {
        this.onTrigger({
          stiffness: getStiffness(this.paramsA),
          mass: this.paramsA.mass,
          direction: dir,
        });
      }
      return;
    }
    this.interruptTo(nextTarget);
  }

  interruptTo(newTarget) {
    this.isDragging = false;
    const xA = this.springA.x;
    const vA = this.springA.v;
    const xB = this.springB.x;
    const vB = this.springB.v;
    const wasMoving = !this.springA.settled || Math.abs(vA) > 0.02;

    this.crossingCountA = 0;
    this.crossingCountB = 0;

    this.springA = {
      x: xA,
      v: vA,
      x0: xA,
      v0: vA,
      target: newTarget,
      elapsed: 0.0,
      settled: false,
    };
    this.springB = {
      x: xB,
      v: vB,
      x0: xB,
      v0: vB,
      target: newTarget,
      elapsed: 0.0,
      settled: false,
    };

    if (this.reduceMotion) {
      this._snapBothToTarget();
      return;
    }

    if (wasMoving) {
      this.interruptCount += 1;
      this._pushTrail(xA, vA, true);
      if (this.onInterrupt) {
        this.onInterrupt({
          stiffness: getStiffness(this.paramsA),
          velocity: vA,
        });
      }
    } else if (this.onTrigger) {
      this.onTrigger({
        stiffness: getStiffness(this.paramsA),
        mass: this.paramsA.mass,
        direction: newTarget >= xA ? 1 : -1,
      });
    }
    this.isRunning = true;
  }

  beginDrag(x) {
    const clampedX = Math.max(-0.25, Math.min(1.25, x));
    this.isRunning = false;
    this.isDragging = true;
    this.lastDragX = clampedX;
    this.dragVelocity = 0.0;
    this.springA.x = clampedX;
    this.springA.v = 0.0;
    this.springA.settled = false;
    // Sync springB in lockstep so both A and B follow the user's hand and race fairly on fling release
    this.springB.x = clampedX;
    this.springB.v = 0.0;
    this.springB.settled = false;
    this.phaseTrailA = [];
    this._pushTrail(clampedX, 0.0, false);
  }

  updateDrag(x, dt) {
    if (!this.isDragging) return;
    const clampedX = Math.max(-0.25, Math.min(1.25, x));
    if (dt > 1e-4) {
      const instV = (clampedX - this.lastDragX) / dt;
      // Exponential smoothing prevents noisy pointer deltas on fling release
      this.dragVelocity = this.dragVelocity * 0.55 + Math.max(-16, Math.min(16, instV)) * 0.45;
    }
    this.lastDragX = clampedX;
    this.springA.x = clampedX;
    this.springA.v = this.dragVelocity;
    this.springB.x = clampedX;
    this.springB.v = this.dragVelocity;
    this._pushTrail(clampedX, this.dragVelocity, false);
  }

  endDragFling(x, velocity = null) {
    if (!this.isDragging) return;
    this.isDragging = false;
    const finalX = Math.max(-0.25, Math.min(1.25, x));
    const finalV =
      velocity !== null && Number.isFinite(velocity)
        ? Math.max(-16, Math.min(16, velocity))
        : this.dragVelocity;

    // Snap toward whichever end momentum + position favor
    const projected = finalX + finalV * 0.14;
    const newTarget = projected >= 0.5 ? 1.0 : 0.0;

    this.crossingCountA = 0;
    this.crossingCountB = 0;

    this.springA = {
      x: finalX,
      v: finalV,
      x0: finalX,
      v0: finalV,
      target: newTarget,
      elapsed: 0.0,
      settled: false,
    };
    this.springB = {
      x: finalX,
      v: finalV,
      x0: finalX,
      v0: finalV,
      target: newTarget,
      elapsed: 0.0,
      settled: false,
    };
    this.scrubTime = 0.0;
    if (this.reduceMotion) {
      this._snapBothToTarget();
      return;
    }
    this.interruptCount += 1;
    this._pushTrail(finalX, finalV, true);
    this.isRunning = true;
    if (this.onTrigger) {
      this.onTrigger({
        stiffness: getStiffness(this.paramsA),
        mass: this.paramsA.mass,
        direction: newTarget >= finalX ? 1 : -1,
      });
    }
  }

  pause() {
    this.isRunning = false;
  }

  reset() {
    this.isRunning = false;
    this.isDragging = false;
    this.phaseTrailA = [];
    this.interruptCount = 0;
    this.scrubTime = 0.0;
    this.springA = {
      x: 0.0,
      v: 0.0,
      x0: 0.0,
      v0: 0.0,
      target: 0.0,
      elapsed: 0.0,
      settled: true,
    };
    this.springB = {
      x: 0.0,
      v: 0.0,
      x0: 0.0,
      v0: 0.0,
      target: 0.0,
      elapsed: 0.0,
      settled: true,
    };
  }

  scrubTo(timeSeconds) {
    this.isRunning = false;
    this.isDragging = false;
    const t = Math.max(0.0, Math.min(this.horizon, timeSeconds));
    this.scrubTime = t;
    this.phaseTrailA = [];

    const stA = solveSpringState(t, {
      x0: 0.0,
      v0: this.paramsA.initialVelocity,
      target: 1.0,
      params: this.paramsA,
    });
    const stB = solveSpringState(t, {
      x0: 0.0,
      v0: this.paramsB.initialVelocity,
      target: 1.0,
      params: this.paramsB,
    });

    this.springA = {
      x: stA.position,
      v: stA.velocity,
      x0: 0.0,
      v0: this.paramsA.initialVelocity,
      target: 1.0,
      elapsed: t,
      settled: Math.abs(stA.position - 1.0) < 0.001 && Math.abs(stA.velocity) < 0.005,
    };
    this.springB = {
      x: stB.position,
      v: stB.velocity,
      x0: 0.0,
      v0: this.paramsB.initialVelocity,
      target: 1.0,
      elapsed: t,
      settled: Math.abs(stB.position - 1.0) < 0.001 && Math.abs(stB.velocity) < 0.005,
    };
  }

  stepFrames(deltaFrames) {
    const nextTime = Math.max(0.0, Math.min(this.horizon, this.scrubTime + deltaFrames * FRAME_DURATION));
    this.scrubTo(nextTime);
  }

  /**
   * Advances both springs in <= 1/120s substeps so high-speed interruptions draw crisp curved phase trails.
   * Returns true while active animation should continue; false when settled (idle 0% CPU).
   */
  advance(rawDt) {
    if (!this.isRunning || this.isDragging) return false;
    const clampedDt = Math.max(0.0, Math.min(0.05, rawDt)) * this.playbackSpeed;
    if (clampedDt <= 0) return this.isRunning;

    const steps = Math.max(1, Math.ceil(clampedDt / MAX_SUBSTEP));
    const subDt = clampedDt / steps;
    const prevRunning = this.isRunning;

    for (let i = 0; i < steps; i++) {
      this._stepSingle(this.springA, this.paramsA, subDt, true);
      this._stepSingle(this.springB, this.paramsB, subDt, false);
    }

    this.scrubTime = Math.min(this.horizon, this.springA.elapsed);

    if (this.springA.settled && this.springB.settled) {
      this.isRunning = false;
      if (prevRunning && this.onSettle) {
        this.onSettle();
      }
    }
    return this.isRunning;
  }

  _stepSingle(s, params, dt, isPrimary) {
    if (s.settled) return;
    const prevRel = s.x - s.target;
    s.elapsed += dt;
    const st = solveSpringState(s.elapsed, {
      x0: s.x0,
      v0: s.v0,
      target: s.target,
      params,
    });
    s.x = st.position;
    s.v = st.velocity;

    const newRel = s.x - s.target;
    if (isPrimary) {
      this._pushTrail(s.x, s.v, false);
    }
    if (
      ((prevRel < 0 && newRel >= 0) || (prevRel > 0 && newRel <= 0)) &&
      Math.abs(s.v) > 0.08 &&
      this.onCrossing
    ) {
      const bounceIndex = isPrimary ? this.crossingCountA++ : this.crossingCountB++;
      this.onCrossing({
        stiffness: getStiffness(params),
        velocity: s.v,
        target: s.target,
        isB: !isPrimary,
        bounceIndex,
      });
    }

    if (Math.abs(newRel) < 0.001 && Math.abs(s.v) < 0.005) {
      s.x = s.target;
      s.v = 0.0;
      s.settled = true;
      if (isPrimary) this.onSettleA?.({ mass: params.mass, isB: false });
      else this.onSettleB?.({ mass: params.mass, isB: true });
    }
  }

  _snapBothToTarget() {
    this.springA.x = this.springA.target;
    this.springA.v = 0.0;
    this.springA.elapsed = this.horizon;
    this.springA.settled = true;
    this.springB.x = this.springB.target;
    this.springB.v = 0.0;
    this.springB.elapsed = this.horizon;
    this.springB.settled = true;
    this.scrubTime = this.horizon;
    this.phaseTrailA = [];
    this.isRunning = false;
  }

  _pushTrail(x, v, interrupted) {
    if (this.phaseTrailA.length >= MAX_TRAIL_POINTS) {
      this.phaseTrailA.shift();
    }
    this.phaseTrailA.push({ x, v, interrupted });
  }
}
