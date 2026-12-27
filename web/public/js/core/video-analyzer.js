import { clampParams } from './spring.js';
import { solveSpringState } from './solver.js';

export const SAMPLE_CLIPS = Object.freeze([
  {
    id: 'sheetPop',
    name: 'macOS Sheet Pop',
    filename: 'sample-sheet-pop.mov',
    subtitle: 'Vertical · 0.48s · +0.22',
    isVertical: true,
    truth: { duration: 0.48, bounce: 0.22, mass: 1.0, initialVelocity: 0.0 },
    startTime: 0.1,
  },
  {
    id: 'islandBounce',
    name: 'Dynamic Island',
    filename: 'sample-island-bounce.mov',
    subtitle: 'Horizontal · 0.56s · +0.38',
    isVertical: false,
    truth: { duration: 0.56, bounce: 0.38, mass: 1.0, initialVelocity: 0.0 },
    startTime: 0.1,
  },
  {
    id: 'heavyDrawer',
    name: 'Heavy Drawer',
    filename: 'sample-heavy-drawer.mov',
    subtitle: 'Horizontal · 0.68s · -0.10',
    isVertical: false,
    truth: { duration: 0.68, bounce: -0.1, mass: 1.0, initialVelocity: 0.0 },
    startTime: 0.1,
  },
]);

export class VideoAnalysisError extends Error {
  constructor(code, message) {
    super(message);
    this.name = 'VideoAnalysisError';
    this.code = code;
  }
}

/**
 * Pure 3D coarse grid search + 260-iteration Nelder-Mead simplex fit in [duration, bounce, startTime].
 * Exported directly for headless Node unit testing.
 */
export function fitSpringFromSamples(samples) {
  if (!Array.isArray(samples) || samples.length < 12) {
    throw new VideoAnalysisError(
      'tooFewFrames',
      'The clip is too short to fit a spring (needs at least 12 frames).'
    );
  }

  const maxT = Math.max(0.4, samples[samples.length - 1].t || 1.0);
  const count = samples.length;

  function loss(duration, bounce, startTime) {
    if (
      duration < 0.08 ||
      duration > 2.5 ||
      bounce < -0.55 ||
      bounce > 0.85 ||
      startTime < -0.05 ||
      startTime > maxT * 0.55
    ) {
      return 1e9;
    }
    const params = clampParams({ duration, bounce, mass: 1.0, initialVelocity: 0.0 });
    let sse = 0.0;
    for (let i = 0; i < count; i++) {
      const s = samples[i];
      const pred = solveSpringState(s.t - startTime, {
        x0: 0.0,
        v0: 0.0,
        target: 1.0,
        params,
      }).position;
      const err = pred - s.y;
      sse += err * err;
    }
    return sse / count;
  }

  let best = { d: 0.45, b: 0.1, t0: 0.0, mse: Number.POSITIVE_INFINITY };
  const t0Limit = Math.min(0.32, maxT * 0.3);

  for (let d = 0.14; d <= 1.251; d += 0.06) {
    for (let b = -0.3; b <= 0.721; b += 0.12) {
      for (let t0 = 0.0; t0 <= t0Limit + 1e-6; t0 += 0.025) {
        const mse = loss(d, b, t0);
        if (mse < best.mse) {
          best = { d, b, t0, mse };
        }
      }
    }
  }

  let simplex = [
    [best.d, best.b, best.t0],
    [best.d + 0.05, best.b, best.t0],
    [best.d, best.b + 0.08, best.t0],
    [best.d, best.b, best.t0 + 0.02],
  ];

  const f = (v) => loss(v[0], v[1], v[2]);

  for (let iter = 0; iter < 260; iter++) {
    simplex.sort((a, b) => f(a) - f(b));
    const b0 = simplex[0];
    const worst = simplex[3];
    const c = [0, 0, 0];
    for (let i = 0; i < 3; i++) {
      for (let j = 0; j < 3; j++) c[j] += simplex[i][j] / 3.0;
    }

    const refl = [0, 1, 2].map((j) => c[j] + (c[j] - worst[j]));
    const fr = f(refl);
    const fb0 = f(b0);

    if (fr < fb0) {
      const expPt = [0, 1, 2].map((j) => c[j] + 2.0 * (refl[j] - c[j]));
      simplex[3] = f(expPt) < fr ? expPt : refl;
    } else if (fr < f(simplex[2])) {
      simplex[3] = refl;
    } else {
      const con = [0, 1, 2].map((j) => c[j] + 0.5 * (worst[j] - c[j]));
      if (f(con) < f(worst)) {
        simplex[3] = con;
      } else {
        for (let i = 1; i < 4; i++) {
          simplex[i] = [0, 1, 2].map((j) => b0[j] + 0.5 * (simplex[i][j] - b0[j]));
        }
      }
    }
  }

  simplex.sort((a, b) => f(a) - f(b));
  const opt = simplex[0];
  const mse = f(opt);

  let meanY = 0.0;
  for (let i = 0; i < count; i++) meanY += samples[i].y;
  meanY /= count;

  let sst = 0.0;
  for (let i = 0; i < count; i++) {
    const dy = samples[i].y - meanY;
    sst += dy * dy;
  }
  sst /= count;

  const r2 = sst > 1e-12 ? Math.max(0.0, 1.0 - mse / sst) : 0.0;
  return {
    duration: opt[0],
    bounce: opt[1],
    startTime: opt[2],
    rmse: Math.sqrt(mse),
    r2,
  };
}

/**
 * Tracks a moving object across RGBA frame buffers using 4-corner background differencing,
 * automatically falling back to frame-0 pixel differencing for gradient/textured backgrounds.
 * Each frame: { time, width, height, data: Uint8ClampedArray, snapshotURL?: string }
 */
export function trackFramesToCentroids(frames, { threshold = 55 } = {}) {
  if (!Array.isArray(frames) || frames.length < 12) {
    throw new VideoAnalysisError(
      'tooFewFrames',
      'The clip is too short to fit a spring (needs at least 12 frames).'
    );
  }

  const runPass = (mode) => {
    const centroids = [];
    const first = frames[0];
    const w0 = first.width;
    const h0 = first.height;
    const d0 = first.data;

    let bgR = 26;
    let bgG = 26;
    let bgB = 28;

    if (mode === 'corner') {
      const corners = [
        [2, 2],
        [Math.max(0, w0 - 3), 2],
        [2, Math.max(0, h0 - 3)],
        [Math.max(0, w0 - 3), Math.max(0, h0 - 3)],
      ];
      let sr = 0;
      let sg = 0;
      let sb = 0;
      for (const [cx, cy] of corners) {
        const idx = (cy * w0 + cx) * 4;
        sr += d0[idx];
        sg += d0[idx + 1];
        sb += d0[idx + 2];
      }
      bgR = sr / 4;
      bgG = sg / 4;
      bgB = sb / 4;
    }

    let anchorX = 0;
    let anchorY = 0;
    let peakDisp = -1;
    let peakIndex = 0;
    let peakCrosshair = null;

    for (let fIdx = 0; fIdx < frames.length; fIdx++) {
      const frame = frames[fIdx];
      const { width, height, data, time } = frame;
      if (mode === 'frame0' && (width !== w0 || height !== h0)) continue;
      const stepY = Math.max(1, Math.floor(height / 120));
      const stepX = Math.max(1, Math.floor(width / 200));

      let sumX = 0;
      let sumY = 0;
      let sumW = 0;

      for (let y = 0; y < height; y += stepY) {
        for (let x = 0; x < width; x += stepX) {
          const i = (y * width + x) * 4;
          const refR = mode === 'corner' ? bgR : d0[i];
          const refG = mode === 'corner' ? bgG : d0[i + 1];
          const refB = mode === 'corner' ? bgB : d0[i + 2];
          const diff =
            Math.abs(data[i] - refR) +
            Math.abs(data[i + 1] - refG) +
            Math.abs(data[i + 2] - refB);
          if (diff > threshold) {
            sumX += x * diff;
            sumY += y * diff;
            sumW += diff;
          }
        }
      }

      if (sumW > 120) {
        const cx = sumX / sumW;
        const cy = sumY / sumW;
        if (centroids.length === 0) {
          anchorX = cx;
          anchorY = cy;
        }
        centroids.push({ time, cx, cy, width, height, weight: sumW });
        const disp = Math.hypot(cx - anchorX, cy - anchorY);
        if (disp > peakDisp) {
          peakDisp = disp;
          peakIndex = fIdx;
          peakCrosshair = { x: cx / Math.max(1, width), y: cy / Math.max(1, height) };
        }
      }
    }

    return { centroids, peakIndex, peakCrosshair, peakDisp };
  };

  let res = runPass('corner');
  const rangeX =
    res.centroids.length > 0
      ? Math.max(...res.centroids.map((c) => c.cx)) - Math.min(...res.centroids.map((c) => c.cx))
      : 0;
  const rangeY =
    res.centroids.length > 0
      ? Math.max(...res.centroids.map((c) => c.cy)) - Math.min(...res.centroids.map((c) => c.cy))
      : 0;

  if (res.centroids.length < 12 || Math.max(rangeX, rangeY) <= 6) {
    const fallback = runPass('frame0');
    if (fallback.centroids.length >= 12) {
      res = fallback;
    }
  }

  return res;
}

export function refitAxis(session, preferredAxis = 'auto') {
  const startClock = typeof performance !== 'undefined' ? performance.now() : Date.now();
  const { centroids, clipName, fps, peakIndex, peakCrosshair, peakFrameURL } = session;

  if (!centroids || centroids.length < 12) {
    throw new VideoAnalysisError(
      'tooFewFrames',
      'The clip is too short to fit a spring (needs at least 12 frames).'
    );
  }

  const xs = centroids.map((c) => c.cx);
  const ys = centroids.map((c) => c.cy);
  const rangeX = Math.max(...xs) - Math.min(...xs);
  const rangeY = Math.max(...ys) - Math.min(...ys);

  let useHorizontal;
  if (preferredAxis === 'x') useHorizontal = true;
  else if (preferredAxis === 'y') useHorizontal = false;
  else useHorizontal = rangeX >= rangeY;

  const activeSpan = useHorizontal ? rangeX : rangeY;
  if (activeSpan <= 6.0) {
    throw new VideoAnalysisError(
      'insufficientMotion',
      'No distinct moving object was detected. Try a cropped clip with a clear start and end position.'
    );
  }

  const values = useHorizontal ? xs : ys;
  const times = centroids.map((c) => c.time);
  const tBase = times[0];
  const headCount = Math.min(3, values.length);
  const tailCount = Math.min(8, values.length);
  const x0 = values.slice(0, headCount).reduce((a, b) => a + b, 0) / headCount;
  const x1 = values.slice(-tailCount).reduce((a, b) => a + b, 0) / tailCount;
  const signedSpan = x1 - x0;

  if (Math.abs(signedSpan) <= 4.0) {
    throw new VideoAnalysisError(
      'insufficientMotion',
      'The object returned too close to its starting point to extract a spring curve.'
    );
  }

  const normalized = times.map((t, i) => ({
    t: t - tBase,
    y: (values[i] - x0) / signedSpan,
  }));

  const fit = fitSpringFromSamples(normalized);
  const endClock = typeof performance !== 'undefined' ? performance.now() : Date.now();
  const totalDur = Math.max(0.05, times[times.length - 1] - tBase);

  return {
    clipName,
    fps,
    frameCount: centroids.length,
    durationSeconds: totalDur,
    axisUsed: useHorizontal ? 'Horizontal (X)' : 'Vertical (Y)',
    rawSamples: normalized.map((s, i) => ({
      id: i,
      time: s.t,
      normalizedValue: s.y,
      nx: centroids[i].cx / Math.max(1, centroids[i].width),
      ny: centroids[i].cy / Math.max(1, centroids[i].height),
    })),
    fittedParams: clampParams({
      duration: fit.duration,
      bounce: fit.bounce,
      mass: 1.0,
      initialVelocity: 0.0,
    }),
    startTime: fit.startTime,
    rmse: fit.rmse,
    r2: fit.r2,
    previewFrameURL: peakFrameURL || null,
    trackedCrosshair: peakCrosshair,
    peakFrameIndex: peakIndex,
    processingMillis: endClock - startClock,
  };
}

function drawSyntheticScene(ctx, width, height, clip, progress) {
  ctx.fillStyle = '#141518';
  ctx.fillRect(0, 0, width, height);

  ctx.strokeStyle = 'rgba(255,255,255,0.09)';
  ctx.lineWidth = Math.max(1, width / 320);
  ctx.beginPath();
  if (clip.isVertical) {
    ctx.moveTo(width / 2, (24 * height) / 180);
    ctx.lineTo(width / 2, height - (24 * height) / 180);
  } else {
    ctx.moveTo((28 * width) / 320, height / 2);
    ctx.lineTo(width - (28 * width) / 320, height / 2);
  }
  ctx.stroke();

  const s = width / 320;
  const w = (clip.isVertical ? 96 : 64) * s;
  const h = (clip.isVertical ? 46 : 44) * s;
  const x = clip.isVertical
    ? width / 2 - w / 2
    : 42 * s + progress * (width - 84 * s - w);
  const y = clip.isVertical
    ? height - 26 * s - h - progress * (height - 56 * s - h)
    : height / 2 - h / 2;

  ctx.fillStyle = '#F2F3F5';
  roundRect(ctx, x, y, w, h, 9 * s);
  ctx.fill();

  ctx.fillStyle = '#0066CC';
  roundRect(ctx, x + 10 * s, y + 12 * s, w - 20 * s, 6 * s, 3 * s);
  ctx.fill();
}

/**
 * Generates genuine 90-frame pixel buffers onto an offscreen canvas with the target spring,
 * then runs them through the EXACT same pixel-differencing tracker used for real user videos.
 */
export async function analyzeSyntheticClip(clipId, preferredAxis = 'auto', onProgress = null) {
  const clip = SAMPLE_CLIPS.find((c) => c.id === clipId) || SAMPLE_CLIPS[0];
  const width = 320;
  const height = 180;
  const fps = 60;
  const frameCount = 90;

  const canvas = document.createElement('canvas');
  canvas.width = width;
  canvas.height = height;
  const ctx = canvas.getContext('2d', { willReadFrequently: true });

  const frames = [];

  for (let i = 0; i < frameCount; i++) {
    const t = i / fps;
    const progress = solveSpringState(t - clip.startTime, {
      x0: 0.0,
      v0: 0.0,
      target: 1.0,
      params: clip.truth,
    }).position;

    drawSyntheticScene(ctx, width, height, clip, progress);
    const img = ctx.getImageData(0, 0, width, height);
    frames.push({ time: t, width, height, data: img.data });

    if (i % 15 === 0 && onProgress) {
      onProgress((i + 1) / frameCount);
      await new Promise((r) => setTimeout(r, 0));
    }
  }

  const tracked = trackFramesToCentroids(frames);
  if (onProgress) onProgress(0.95);

  // Render crisp 2x (640x360) snapshot of the peak frame for razor-sharp retina display
  const hiCanvas = document.createElement('canvas');
  hiCanvas.width = 640;
  hiCanvas.height = 360;
  const hiCtx = hiCanvas.getContext('2d');
  const peakT = tracked.peakIndex / fps;
  const peakProg = solveSpringState(peakT - clip.startTime, {
    x0: 0.0,
    v0: 0.0,
    target: 1.0,
    params: clip.truth,
  }).position;
  drawSyntheticScene(hiCtx, 640, 360, clip, peakProg);

  const session = {
    clipName: clip.name,
    fps,
    centroids: tracked.centroids,
    peakIndex: tracked.peakIndex,
    peakCrosshair: tracked.peakCrosshair,
    peakFrameURL: hiCanvas.toDataURL('image/png'),
  };

  if (onProgress) onProgress(1.0);
  const result = refitAxis(session, preferredAxis);
  return { session, result };
}

/**
 * Decodes an uploaded video file in-browser via offscreen <video> + <canvas> frame capture.
 */
export async function analyzeVideoFile(file, preferredAxis = 'auto', onProgress = null) {
  if (!file || typeof file.size !== 'number' || file.size === 0) {
    throw new VideoAnalysisError(
      'unreadableFile',
      'Choose a valid .mov, .mp4, or .webm screen recording.'
    );
  }
  if (file.size > 100 * 1024 * 1024) {
    throw new VideoAnalysisError(
      'unreadableFile',
      'Please choose a trimmed clip smaller than 100 MB.'
    );
  }

  const deadline = Date.now() + 25000;
  const objectURL = URL.createObjectURL(file);
  const video = document.createElement('video');
  video.muted = true;
  video.playsInline = true;
  video.preload = 'auto';

  try {
    await new Promise((resolve, reject) => {
      const timeout = setTimeout(() => {
        reject(new VideoAnalysisError('unreadableFile', `Timed out opening “${file.name}”.`));
      }, 10000);
      video.addEventListener(
        'loadedmetadata',
        () => {
          clearTimeout(timeout);
          resolve();
        },
        { once: true }
      );
      video.addEventListener(
        'error',
        () => {
          clearTimeout(timeout);
          reject(
            new VideoAnalysisError(
              'unreadableFile',
              `Could not decode “${file.name}”. Try H.264 .mp4, .mov, or .webm.`
            )
          );
        },
        { once: true }
      );
      video.src = objectURL;
    });

    if (!video.videoWidth || !video.videoHeight) {
      throw new VideoAnalysisError('noVideoTrack', 'This file does not contain a readable video track.');
    }

    const duration = Math.min(3.5, Math.max(0.0, Number(video.duration) || 0));
    if (duration < 0.2) {
      throw new VideoAnalysisError(
        'tooFewFrames',
        'The clip is too short to fit a spring (needs at least 12 frames / 0.2s).'
      );
    }

    const maxW = 320;
    const scale = Math.min(1, maxW / video.videoWidth);
    const width = Math.max(32, Math.round(video.videoWidth * scale));
    const height = Math.max(24, Math.round(video.videoHeight * scale));

    const canvas = document.createElement('canvas');
    canvas.width = width;
    canvas.height = height;
    const ctx = canvas.getContext('2d', { willReadFrequently: true });

    const targetFrames = Math.min(110, Math.max(24, Math.round(duration * 30)));
    const frames = [];

    for (let i = 0; i < targetFrames; i++) {
      if (Date.now() > deadline) {
        throw new VideoAnalysisError('unreadableFile', 'Video decoding timed out. Try a shorter clip.');
      }
      const t = (duration * i) / (targetFrames - 1);
      await seekVideo(video, t);
      ctx.drawImage(video, 0, 0, width, height);
      const img = ctx.getImageData(0, 0, width, height);
      frames.push({ time: t, width, height, data: img.data });
      if (onProgress) onProgress((i + 1) / (targetFrames + 4));
    }

    const tracked = trackFramesToCentroids(frames);
    const peakTime = (duration * tracked.peakIndex) / (targetFrames - 1);
    await seekVideo(video, peakTime);
    const hiCanvas = document.createElement('canvas');
    const hiW = Math.min(640, video.videoWidth);
    const hiScale = hiW / video.videoWidth;
    hiCanvas.width = Math.max(32, Math.round(video.videoWidth * hiScale));
    hiCanvas.height = Math.max(24, Math.round(video.videoHeight * hiScale));
    hiCanvas.getContext('2d').drawImage(video, 0, 0, hiCanvas.width, hiCanvas.height);

    const session = {
      clipName: file.name.replace(/\.(mov|mp4|m4v|webm)$/i, ''),
      fps: targetFrames / duration,
      centroids: tracked.centroids,
      peakIndex: tracked.peakIndex,
      peakCrosshair: tracked.peakCrosshair,
      peakFrameURL: hiCanvas.toDataURL('image/png'),
    };

    if (onProgress) onProgress(1.0);
    const result = refitAxis(session, preferredAxis);
    return { session, result };
  } finally {
    video.pause();
    video.removeAttribute('src');
    video.load();
    URL.revokeObjectURL(objectURL);
  }
}

function seekVideo(video, targetTime) {
  return new Promise((resolve, reject) => {
    const clamped = Math.max(0, Math.min(Math.max(0, (video.duration || 0) - 0.001), targetTime));
    if (Math.abs(video.currentTime - clamped) < 0.002) {
      resolve();
      return;
    }
    const timer = setTimeout(() => {
      cleanup();
      resolve();
    }, 1500);
    const onSeeked = () => {
      cleanup();
      resolve();
    };
    const onError = () => {
      cleanup();
      reject(new VideoAnalysisError('unreadableFile', 'Frame seek failed while decoding video.'));
    };
    const cleanup = () => {
      clearTimeout(timer);
      video.removeEventListener('seeked', onSeeked);
      video.removeEventListener('error', onError);
    };
    video.addEventListener('seeked', onSeeked, { once: true });
    video.addEventListener('error', onError, { once: true });
    video.currentTime = clamped;
  });
}

function roundRect(ctx, x, y, w, h, r) {
  ctx.beginPath();
  ctx.moveTo(x + r, y);
  ctx.arcTo(x + w, y, x + w, y + h, r);
  ctx.arcTo(x + w, y + h, x, y + h, r);
  ctx.arcTo(x, y + h, x, y, r);
  ctx.arcTo(x, y, x + w, y, r);
  ctx.closePath();
}
