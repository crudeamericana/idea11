/**
 * Procedural mechanical foley engine modeled on Apple Taptic / Braun / Teenage Engineering switches.
 * Uses cached white-noise burst buffers, micro-attack envelopes (zero speaker clicks),
 * stereo panning (A left / B right) so users literally hear the A vs B race,
 * and safe try/catch guards so muted/headless browsers emit zero warnings.
 */
export class VernierAudioEngine {
  constructor() {
    this.isEnabled = false;
    this.ctx = null;
    this.noiseBuffer = null;
    this.reduceMotion = false;
    this.lastScrubTime = 0;
  }

  setEnabled(enabled) {
    this.isEnabled = Boolean(enabled);
    if (this.isEnabled) {
      this._ensureContext();
    }
  }

  setReduceMotion(enabled) {
    this.reduceMotion = Boolean(enabled);
  }

  unlock() {
    if (!this.isEnabled) return;
    this._ensureContext();
  }

  /**
   * Tactile switch / detent release click + low-mid mechanical thock.
   * Plays on every trigger, click, and fling release so overdamped springs feel alive too.
   */
  playTrigger({ stiffness = 220, mass = 1.0, direction = 1 } = {}) {
    const ctx = this._readyCtx();
    if (!ctx) return;

    try {
      const now = ctx.currentTime;
      const ratio = Math.sqrt(Math.max(10, stiffness) / Math.max(0.2, mass));
      const dirMult = direction >= 0 ? 1.05 : 0.94;

      // Crisp 4ms bandpass noise click (plastic/detent snap)
      const clickFreq = clamp(1850 + ratio * 38, 1900, 3100) * dirMult;
      this._burstNoise(ctx, now, {
        duration: 0.008,
        filterType: 'bandpass',
        freq: clickFreq,
        Q: 2.2,
        gain: 0.11,
        pan: -0.18,
      });

      // Warm low-mid body thock
      const startF = clamp(135 + ratio * 2.1, 120, 210) * dirMult;
      const endF = Math.max(52, startF * 0.46);
      this._pitchDropOsc(ctx, now, {
        type: 'triangle',
        startFreq: startF,
        endFreq: endF,
        duration: 0.036,
        gain: 0.11,
        pan: -0.18,
      });
    } catch {
      // swallow audio scheduling errors safely
    }
  }

  /**
   * Crisp double-transient escapement catch for mid-flight C¹ velocity interruptions.
   */
  playInterrupt({ stiffness = 220, velocity = 3 } = {}) {
    const ctx = this._readyCtx();
    if (!ctx) return;

    try {
      const now = ctx.currentTime;
      const vNorm = clamp(Math.abs(velocity) / 10, 0.25, 1.0);
      const resFreq = clamp(640 + Math.sqrt(Math.max(10, stiffness)) * 22, 640, 1240);

      // Sharp first catch transient
      this._burstNoise(ctx, now, {
        duration: 0.006,
        filterType: 'bandpass',
        freq: 2700,
        Q: 2.8,
        gain: 0.09 + vNorm * 0.05,
        pan: -0.15,
      });

      // Second subtle damped escapement resonator ping (8ms later)
      this._pitchDropOsc(ctx, now + 0.007, {
        type: 'sine',
        startFreq: resFreq,
        endFreq: resFreq * 0.72,
        duration: 0.026,
        gain: 0.055 + vNorm * 0.045,
        pan: -0.15,
      });
    } catch {
      // ignore
    }
  }

  /**
   * Velocity-proportional warm wood-thock on target detent crossings.
   * Stereo-panned (A left / B right) and pitch-separated so A vs B timing races are audible.
   */
  playCrossing({ stiffness = 220, velocity = 2, isB = false, bounceIndex = 0 } = {}) {
    const ctx = this._readyCtx();
    if (!ctx) return;

    try {
      const now = ctx.currentTime;
      const decay = Math.pow(0.76, Math.max(0, Math.min(8, bounceIndex)));
      const vNorm = clamp(Math.abs(velocity) / 8, 0.18, 1.0);
      const bScale = isB ? 0.42 : 1.0;
      const bPitch = isB ? 1.45 : 1.0;
      const pan = isB ? 0.35 : -0.35;

      const noiseFreq = clamp(480 + Math.sqrt(Math.max(10, stiffness)) * 18, 480, 950) * bPitch;
      const bodyFreq = clamp(240 + Math.sqrt(Math.max(10, stiffness)) * 11, 240, 520) * bPitch;
      const totalGain = (0.045 + vNorm * 0.095) * decay * bScale;

      this._burstNoise(ctx, now, {
        duration: 0.011,
        filterType: 'bandpass',
        freq: noiseFreq,
        Q: 2.0,
        gain: totalGain * 0.9,
        pan,
      });

      this._pitchDropOsc(ctx, now, {
        type: 'triangle',
        startFreq: bodyFreq,
        endFreq: Math.max(70, bodyFreq * 0.56),
        duration: 0.028,
        gain: totalGain,
        pan,
      });
    } catch {
      // ignore
    }
  }

  /**
   * Soft felt landing thud when a spring locks into rest.
   */
  playSettle({ mass = 1.0, isB = false } = {}) {
    const ctx = this._readyCtx();
    if (!ctx) return;

    try {
      const now = ctx.currentTime;
      const mFactor = clamp(1.18 - Math.sqrt(Math.max(0.2, mass)) * 0.18, 0.72, 1.15);
      const startF = (isB ? 138 : 105) * mFactor;
      const endF = (isB ? 76 : 58) * mFactor;
      const gain = isB ? 0.028 : 0.055;
      const pan = isB ? 0.3 : -0.3;

      this._pitchDropOsc(ctx, now, {
        type: 'sine',
        startFreq: startF,
        endFreq: endF,
        duration: 0.036,
        gain,
        pan,
      });
    } catch {
      // ignore
    }
  }

  /**
   * Whisper-quiet rotary-encoder micro-tick when dragging/scrubbing across quarter detents.
   * Rate-limited to >= 28ms so fast scrubs sound smooth, not buzzy.
   */
  playScrubTick({ value = 0.5 } = {}) {
    const ctx = this._readyCtx();
    if (!ctx) return;

    const nowMs = typeof performance !== 'undefined' ? performance.now() : Date.now();
    if (nowMs - this.lastScrubTime < 28) return;
    this.lastScrubTime = nowMs;

    try {
      const now = ctx.currentTime;
      const freq = 2300 + clamp(value, 0, 1.2) * 520;
      this._burstNoise(ctx, now, {
        duration: 0.005,
        filterType: 'bandpass',
        freq,
        Q: 3.5,
        gain: 0.034,
        pan: 0,
      });
    } catch {
      // ignore
    }
  }

  /**
   * Backward-compatible alias forwarding to playCrossing.
   */
  playTick(opts = {}) {
    this.playCrossing(opts);
  }

  _burstNoise(ctx, startTime, { duration, filterType, freq, Q, gain, pan }) {
    const buf = this._getNoiseBuffer(ctx);
    if (!buf) return;
    const src = ctx.createBufferSource();
    src.buffer = buf;

    const filter = ctx.createBiquadFilter();
    filter.type = filterType;
    filter.frequency.setValueAtTime(freq, startTime);
    filter.Q.setValueAtTime(Q, startTime);

    const env = ctx.createGain();
    env.gain.setValueAtTime(0.0001, startTime);
    env.gain.linearRampToValueAtTime(Math.max(0.0002, gain), startTime + 0.0012);
    env.gain.exponentialRampToValueAtTime(0.0001, startTime + Math.max(0.004, duration));

    const out = this._connectPan(ctx, env, pan);
    src.connect(filter).connect(env);
    out.connect(ctx.destination);

    src.start(startTime);
    src.stop(startTime + duration + 0.006);
  }

  _pitchDropOsc(ctx, startTime, { type, startFreq, endFreq, duration, gain, pan }) {
    const osc = ctx.createOscillator();
    osc.type = type;
    osc.frequency.setValueAtTime(Math.max(30, startFreq), startTime);
    osc.frequency.exponentialRampToValueAtTime(Math.max(30, endFreq), startTime + Math.max(0.005, duration));

    const env = ctx.createGain();
    env.gain.setValueAtTime(0.0001, startTime);
    env.gain.linearRampToValueAtTime(Math.max(0.0002, gain), startTime + 0.0015);
    env.gain.exponentialRampToValueAtTime(0.0001, startTime + Math.max(0.006, duration));

    const out = this._connectPan(ctx, env, pan);
    osc.connect(env);
    out.connect(ctx.destination);

    osc.start(startTime);
    osc.stop(startTime + duration + 0.008);
  }

  _connectPan(ctx, node, pan) {
    if (pan && typeof ctx.createStereoPanner === 'function') {
      const panner = ctx.createStereoPanner();
      panner.pan.setValueAtTime(clamp(pan, -1, 1), ctx.currentTime);
      node.connect(panner);
      return panner;
    }
    return node;
  }

  _getNoiseBuffer(ctx) {
    if (this.noiseBuffer) return this.noiseBuffer;
    try {
      const length = Math.max(256, Math.round(ctx.sampleRate * 0.06));
      const buffer = ctx.createBuffer(1, length, ctx.sampleRate);
      const data = buffer.getChannelData(0);
      for (let i = 0; i < length; i++) {
        data[i] = Math.random() * 2 - 1;
      }
      this.noiseBuffer = buffer;
      return buffer;
    } catch {
      return null;
    }
  }

  _readyCtx() {
    if (!this.isEnabled || this.reduceMotion) return null;
    const ctx = this._ensureContext();
    if (!ctx || ctx.state !== 'running') return null;
    return ctx;
  }

  _ensureContext() {
    if (typeof window === 'undefined') return null;
    const AudioCtx = window.AudioContext || window.webkitAudioContext;
    if (!AudioCtx) return null;
    if (!this.ctx) {
      try {
        this.ctx = new AudioCtx();
      } catch {
        return null;
      }
    }
    if (this.ctx.state === 'suspended') {
      this.ctx.resume().catch(() => {});
    }
    return this.ctx;
  }
}

function clamp(v, lo, hi) {
  return v < lo ? lo : v > hi ? hi : v;
}
