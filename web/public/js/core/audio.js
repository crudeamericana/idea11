export class VernierAudioEngine {
  constructor() {
    this.isEnabled = false;
    this.ctx = null;
    this.reduceMotion = false;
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

  playTick({ stiffness = 220, velocity = 2, accent = false } = {}) {
    if (!this.isEnabled || this.reduceMotion) return;
    const ctx = this._ensureContext();
    if (!ctx || ctx.state !== 'running') return;

    const now = ctx.currentTime;
    const duration = accent ? 0.024 : 0.014;
    const baseFreq = Math.min(2400, Math.max(620, 740 + Math.sqrt(Math.max(10, stiffness)) * 34));
    const gainVal =
      Math.min(0.24, Math.max(0.04, 0.07 + Math.min(1, Math.abs(velocity) / 8) * 0.12)) *
      (accent ? 1.2 : 0.85);

    const osc1 = ctx.createOscillator();
    const osc2 = ctx.createOscillator();
    const g1 = ctx.createGain();
    const g2 = ctx.createGain();
    const master = ctx.createGain();

    osc1.type = 'sine';
    osc1.frequency.setValueAtTime(baseFreq, now);
    osc2.type = 'sine';
    osc2.frequency.setValueAtTime(baseFreq * 2.71, now);

    g1.gain.setValueAtTime(1.0, now);
    g2.gain.setValueAtTime(0.32, now);

    master.gain.setValueAtTime(gainVal, now);
    master.gain.exponentialRampToValueAtTime(0.0001, now + duration);

    osc1.connect(g1).connect(master);
    osc2.connect(g2).connect(master);
    master.connect(ctx.destination);

    osc1.start(now);
    osc2.start(now);
    osc1.stop(now + duration + 0.005);
    osc2.stop(now + duration + 0.005);
  }

  playSettle() {
    this.playTick({ stiffness: 110, velocity: 1, accent: false });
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
