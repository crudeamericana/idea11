import {
  SAMPLE_CLIPS,
  analyzeSyntheticClip,
  analyzeVideoFile,
  refitAxis,
} from '../core/video-analyzer.js';
import { solveSpringState } from '../core/solver.js';
import { exportCode } from '../core/exporter.js';
import { renderHighlightedCode } from '../core/highlighter.js';
import { getCanvasPalette, resizeHiDPICanvas } from './theme.js';

const MONO_FONT = 'ui-monospace, "SF Mono", "JetBrains Mono", Menlo, monospace';

export class ReverseEngineerView {
  constructor({ onLoadA, onLoadB, onSave, onCopy, onToast }) {
    this.onLoadA = onLoadA;
    this.onLoadB = onLoadB;
    this.onSave = onSave;
    this.onCopy = onCopy;
    this.onToast = onToast;

    this.axis = 'auto';
    this.currentSession = null;
    this.currentResult = null;
    this.busy = false;

    this.dropzone = document.getElementById('reverse-dropzone');
    this.fileInput = document.getElementById('video-file-input');
    this.chooseBtn = document.getElementById('btn-choose-video');
    this.sampleChips = document.getElementById('sample-chips');
    this.progressWrap = document.getElementById('reverse-progress-wrap');
    this.progressBar = document.getElementById('reverse-progress');
    this.progressLabel = document.getElementById('reverse-progress-label');
    this.errorBox = document.getElementById('reverse-error');
    this.resultsBox = document.getElementById('reverse-results');
    this.stepsBox = document.getElementById('reverse-steps');

    this.frameCanvas = document.getElementById('rev-frame-canvas');
    this.plotCanvas = document.getElementById('rev-plot-canvas');
    this.codeEl = document.getElementById('rev-code-output');

    this._renderSampleChips();
    this._bindEvents();
  }

  _renderSampleChips() {
    for (const clip of SAMPLE_CLIPS) {
      const btn = document.createElement('button');
      btn.type = 'button';
      btn.className = 'sample-chip';
      btn.dataset.clipId = clip.id;
      const nameNode = document.createTextNode(clip.name);
      const sub = document.createElement('span');
      sub.textContent = clip.subtitle;
      btn.append(nameNode, sub);
      btn.addEventListener('click', () => this.runSample(clip.id));
      this.sampleChips.appendChild(btn);
    }
  }

  _bindEvents() {
    this.chooseBtn.addEventListener('click', () => this.fileInput.click());
    this.fileInput.addEventListener('change', () => {
      const file = this.fileInput.files?.[0];
      if (file) this.analyzeFile(file);
      this.fileInput.value = '';
    });

    const prevent = (e) => {
      e.preventDefault();
      e.stopPropagation();
    };
    ['dragenter', 'dragover'].forEach((ev) => {
      this.dropzone.addEventListener(ev, (e) => {
        prevent(e);
        this.dropzone.classList.add('drag-over');
      });
    });
    ['dragleave', 'drop'].forEach((ev) => {
      this.dropzone.addEventListener(ev, (e) => {
        prevent(e);
        this.dropzone.classList.remove('drag-over');
      });
    });
    this.dropzone.addEventListener('drop', (e) => {
      const file = e.dataTransfer?.files?.[0];
      if (file) this.analyzeFile(file);
    });

    document.querySelectorAll('[data-axis]').forEach((btn) => {
      btn.addEventListener('click', () => {
        const nextAxis = btn.dataset.axis;
        this.axis = nextAxis;
        document.querySelectorAll('[data-axis]').forEach((b) => {
          const active = b.dataset.axis === nextAxis;
          b.classList.toggle('active', active);
          b.setAttribute('aria-pressed', String(active));
        });
        if (this.currentSession) {
          try {
            this.currentResult = refitAxis(this.currentSession, this.axis);
            this._showError(null);
            this.renderResults();
          } catch (err) {
            this._showError(err.message || 'Could not re-fit along selected axis.');
          }
        }
      });
    });

    document.getElementById('btn-rev-load-a').addEventListener('click', () => {
      if (this.currentResult) {
        this.onLoadA(this.currentResult);
      }
    });
    document.getElementById('btn-rev-load-b').addEventListener('click', () => {
      if (this.currentResult) {
        this.onLoadB(this.currentResult);
      }
    });
    document.getElementById('btn-rev-save').addEventListener('click', () => {
      if (this.currentResult) {
        this.onSave(this.currentResult);
      }
    });
    document.getElementById('btn-rev-copy').addEventListener('click', () => {
      if (this.currentResult) {
        const code = exportCode('swiftUI', this.currentResult.clipName, this.currentResult.fittedParams);
        this.onCopy(code, 'Copied recovered SwiftUI snippet');
      }
    });
  }

  async runSample(clipId) {
    if (this.busy) return;
    this.busy = true;
    this._showError(null);
    this._setProgress('Tracking demo clip frames…', 0.08);
    try {
      const { session, result } = await analyzeSyntheticClip(clipId, this.axis, (frac) => {
        this._setProgress('Tracking demo clip frames…', frac);
      });
      this.currentSession = session;
      this.currentResult = result;
      this.renderResults();
      this.onToast?.(`Recovered ${result.clipName} (R² = ${result.r2.toFixed(4)})`);
    } catch (err) {
      this._showError(err.message || 'Failed to analyze sample clip.');
    } finally {
      this.busy = false;
      this.progressWrap.hidden = true;
    }
  }

  async analyzeFile(file) {
    if (this.busy) return;
    this.busy = true;
    this._showError(null);
    this._setProgress(`Analyzing ${file.name}…`, 0.05);
    try {
      const { session, result } = await analyzeVideoFile(file, this.axis, (frac) => {
        this._setProgress(`Analyzing ${file.name}…`, frac);
      });
      this.currentSession = session;
      this.currentResult = result;
      this.renderResults();
      this.onToast?.(`Fitted ${result.clipName} (R² = ${result.r2.toFixed(4)})`);
    } catch (err) {
      this._showError(err.message || 'Could not extract spring curve from video.');
    } finally {
      this.busy = false;
      this.progressWrap.hidden = true;
    }
  }

  _setProgress(label, fraction) {
    this.progressWrap.hidden = false;
    this.progressLabel.textContent = label;
    this.progressBar.value = Math.max(0, Math.min(100, Math.round(fraction * 100)));
  }

  _showError(message) {
    if (!message) {
      this.errorBox.hidden = true;
      this.errorBox.textContent = '';
      return;
    }
    this.errorBox.hidden = false;
    this.errorBox.textContent = message;
  }

  renderResults() {
    const r = this.currentResult;
    if (!r) return;

    this.resultsBox.hidden = false;
    this.stepsBox.hidden = true;

    document.getElementById('rev-clip-title').textContent = r.clipName;
    document.getElementById('rev-clip-meta').textContent = `${Math.round(r.fps)} fps · ${r.frameCount} frames`;
    document.getElementById('rev-r2').textContent = r.r2.toFixed(5);
    document.getElementById('rev-rmse').textContent = r.rmse.toFixed(5);
    document.getElementById('rev-dur').textContent = `${r.fittedParams.duration.toFixed(2)} s`;
    const bnc = r.fittedParams.bounce;
    document.getElementById('rev-bnc').textContent = `${bnc >= 0 ? '+' : ''}${bnc.toFixed(2)}`;
    document.getElementById('rev-axis').textContent = `${r.axisUsed.startsWith('H') ? 'X' : 'Y'} · ${Math.round(r.processingMillis)} ms`;

    const code = exportCode('swiftUI', r.clipName, r.fittedParams);
    renderHighlightedCode(this.codeEl, code, 'swiftUI');

    this._renderPreviewFrame(r);
    this._renderFitPlot(r);
  }

  refreshTheme() {
    if (this.currentResult && !this.resultsBox.hidden) {
      this._renderPreviewFrame(this.currentResult);
      this._renderFitPlot(this.currentResult);
    }
  }

  _renderPreviewFrame(r) {
    const { ctx, width, height } = resizeHiDPICanvas(this.frameCanvas);
    const pal = getCanvasPalette();

    ctx.fillStyle = '#141518';
    ctx.fillRect(0, 0, width, height);

    const drawCrosshair = () => {
      if (!r.trackedCrosshair) return;
      const cx = r.trackedCrosshair.x * width;
      const cy = r.trackedCrosshair.y * height;

      ctx.strokeStyle = pal.crosshairRing;
      ctx.lineWidth = 4;
      ctx.beginPath();
      ctx.arc(cx, cy, 11, 0, Math.PI * 2);
      ctx.moveTo(cx - 18, cy);
      ctx.lineTo(cx - 6, cy);
      ctx.moveTo(cx + 6, cy);
      ctx.lineTo(cx + 18, cy);
      ctx.moveTo(cx, cy - 18);
      ctx.lineTo(cx, cy - 6);
      ctx.moveTo(cx, cy + 6);
      ctx.lineTo(cx, cy + 18);
      ctx.stroke();

      ctx.strokeStyle = pal.crosshairStroke;
      ctx.lineWidth = 1.6;
      ctx.beginPath();
      ctx.arc(cx, cy, 11, 0, Math.PI * 2);
      ctx.moveTo(cx - 18, cy);
      ctx.lineTo(cx - 6, cy);
      ctx.moveTo(cx + 6, cy);
      ctx.lineTo(cx + 18, cy);
      ctx.moveTo(cx, cy - 18);
      ctx.lineTo(cx, cy - 6);
      ctx.moveTo(cx, cy + 6);
      ctx.lineTo(cx, cy + 18);
      ctx.stroke();
    };

    if (r.previewFrameURL) {
      const token = (this._frameRenderToken = (this._frameRenderToken || 0) + 1);
      const img = new Image();
      img.onload = () => {
        if (this._frameRenderToken !== token) return;
        ctx.drawImage(img, 0, 0, width, height);
        drawCrosshair();
      };
      img.src = r.previewFrameURL;
    } else {
      this._frameRenderToken = (this._frameRenderToken || 0) + 1;
      drawCrosshair();
    }
  }

  _renderFitPlot(r) {
    const { ctx, width, height } = resizeHiDPICanvas(this.plotCanvas);
    const pal = getCanvasPalette();
    const pad = { left: 36, right: 16, top: 18, bottom: 26 };
    const plotW = Math.max(40, width - pad.left - pad.right);
    const plotH = Math.max(40, height - pad.top - pad.bottom);

    ctx.clearRect(0, 0, width, height);
    ctx.fillStyle = pal.bg;
    ctx.fillRect(0, 0, width, height);

    const maxT = Math.max(0.2, r.durationSeconds);
    let minY = -0.1;
    let maxY = 1.25;
    for (const s of r.rawSamples) {
      minY = Math.min(minY, s.normalizedValue - 0.08);
      maxY = Math.max(maxY, s.normalizedValue + 0.08);
    }
    const ySpan = Math.max(0.5, maxY - minY);
    const xAt = (t) => pad.left + (t / maxT) * plotW;
    const yAt = (v) => pad.top + plotH - ((v - minY) / ySpan) * plotH;

    // Grid lines
    for (const yv of [0.0, 1.0]) {
      const py = Math.round(yAt(yv)) + 0.5;
      ctx.strokeStyle = yv === 1.0 ? pal.gridStrong : pal.grid;
      if (yv === 1.0) ctx.setLineDash([4, 4]);
      ctx.beginPath();
      ctx.moveTo(pad.left, py);
      ctx.lineTo(width - pad.right, py);
      ctx.stroke();
      ctx.setLineDash([]);

      ctx.fillStyle = pal.textMuted;
      ctx.font = `500 10px ${MONO_FONT}`;
      ctx.textAlign = 'right';
      ctx.textBaseline = 'middle';
      ctx.fillText(yv.toFixed(1), pad.left - 6, py);
    }

    // X ticks
    for (const frac of [0, 0.5, 1]) {
      const t = maxT * frac;
      const px = Math.round(xAt(t)) + 0.5;
      ctx.fillStyle = pal.textMuted;
      ctx.font = `500 10px ${MONO_FONT}`;
      ctx.textAlign = frac === 0 ? 'left' : frac === 1 ? 'right' : 'center';
      ctx.textBaseline = 'top';
      ctx.fillText(`${Math.round(t * 1000)}ms`, px, height - pad.bottom + 7);
    }

    // Tracked raw sample dots
    ctx.fillStyle = pal.curveB;
    for (let i = 0; i < r.rawSamples.length; i++) {
      if (r.rawSamples.length > 75 && i % 2 !== 0) continue;
      const s = r.rawSamples[i];
      ctx.beginPath();
      ctx.arc(xAt(s.time), yAt(s.normalizedValue), 2.3, 0, Math.PI * 2);
      ctx.fill();
    }

    // Analytical fitted spring curve
    ctx.beginPath();
    ctx.strokeStyle = pal.curveA;
    ctx.lineWidth = 2;
    const steps = 160;
    for (let i = 0; i <= steps; i++) {
      const t = (maxT * i) / steps;
      const y = solveSpringState(t - r.startTime, {
        x0: 0.0,
        v0: 0.0,
        target: 1.0,
        params: r.fittedParams,
      }).position;
      const px = xAt(t);
      const py = yAt(y);
      if (i === 0) ctx.moveTo(px, py);
      else ctx.lineTo(px, py);
    }
    ctx.stroke();
  }
}
