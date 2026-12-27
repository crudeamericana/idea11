import test from 'node:test';
import assert from 'node:assert/strict';
import { solveSpringState } from '../public/js/core/solver.js';
import {
  SAMPLE_CLIPS,
  fitSpringFromSamples,
  trackFramesToCentroids,
  refitAxis,
  VideoAnalysisError,
} from '../public/js/core/video-analyzer.js';

test('Nelder-Mead recovers all 3 sample clip truths with R² > 0.999 and RMSE < 0.005', () => {
  for (const clip of SAMPLE_CLIPS) {
    const samples = [];
    for (let i = 0; i < 90; i++) {
      const t = i / 60;
      const y = solveSpringState(t - clip.startTime, {
        x0: 0,
        v0: 0,
        target: 1,
        params: clip.truth,
      }).position;
      samples.push({ t, y });
    }
    const fit = fitSpringFromSamples(samples);
    assert.ok(fit.r2 > 0.999, `${clip.id} R² too low: ${fit.r2}`);
    assert.ok(fit.rmse < 0.005, `${clip.id} RMSE too high: ${fit.rmse}`);
    assert.ok(Math.abs(fit.duration - clip.truth.duration) < 0.025, `${clip.id} duration drift: ${fit.duration}`);
    assert.ok(Math.abs(fit.bounce - clip.truth.bounce) < 0.025, `${clip.id} bounce drift: ${fit.bounce}`);
    assert.ok(Math.abs(fit.startTime - clip.startTime) < 0.015, `${clip.id} startTime drift: ${fit.startTime}`);
  }
});

test('pixel-differencing tracker accurately extracts synthetic frame centroids', () => {
  const width = 160;
  const height = 90;
  const fps = 60;
  const truth = { duration: 0.45, bounce: 0.25, mass: 1.0, initialVelocity: 0.0 };
  const frames = [];

  for (let i = 0; i < 72; i++) {
    const t = i / fps;
    const p = solveSpringState(t - 0.08, { x0: 0, v0: 0, target: 1, params: truth }).position;
    const data = new Uint8ClampedArray(width * height * 4);
    // Dark background #141518
    for (let k = 0; k < data.length; k += 4) {
      data[k] = 20;
      data[k + 1] = 21;
      data[k + 2] = 24;
      data[k + 3] = 255;
    }
    const bx = Math.round(24 + p * 84);
    const by = 32;
    for (let y = by; y < by + 26; y++) {
      for (let x = bx; x < bx + 26; x++) {
        if (x < 0 || x >= width || y < 0 || y >= height) continue;
        const idx = (y * width + x) * 4;
        data[idx] = 240;
        data[idx + 1] = 240;
        data[idx + 2] = 245;
      }
    }
    frames.push({ time: t, width, height, data });
  }

  const tracked = trackFramesToCentroids(frames);
  assert.ok(tracked.centroids.length >= 60);
  const res = refitAxis(
    {
      clipName: 'Synth Box',
      fps,
      centroids: tracked.centroids,
      peakIndex: tracked.peakIndex,
      peakCrosshair: tracked.peakCrosshair,
      peakFrameURL: null,
    },
    'auto'
  );
  assert.equal(res.axisUsed, 'Horizontal (X)');
  assert.ok(res.r2 > 0.99, `R² too low: ${res.r2}`);
  assert.ok(Math.abs(res.fittedParams.duration - truth.duration) < 0.04);
});

test('short clips and static clips throw typed VideoAnalysisError', () => {
  assert.throws(
    () => fitSpringFromSamples([{ t: 0, y: 0 }, { t: 0.1, y: 1 }]),
    (err) => err instanceof VideoAnalysisError && err.code === 'tooFewFrames'
  );

  const staticCentroids = Array.from({ length: 30 }, (_, i) => ({
    time: i / 60,
    cx: 80,
    cy: 45,
    width: 160,
    height: 90,
    weight: 500,
  }));
  assert.throws(
    () =>
      refitAxis(
        {
          clipName: 'Static',
          fps: 60,
          centroids: staticCentroids,
          peakIndex: 0,
          peakCrosshair: { x: 0.5, y: 0.5 },
          peakFrameURL: null,
        },
        'auto'
      ),
    (err) => err instanceof VideoAnalysisError && err.code === 'insufficientMotion'
  );
});
