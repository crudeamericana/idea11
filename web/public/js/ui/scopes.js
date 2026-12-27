import { sampleCurve, analyzeSpring } from '../core/solver.js';
import { getCanvasPalette, resizeHiDPICanvas, drawRoundedRect } from './theme.js';

const MONO_FONT = 'ui-monospace, "SF Mono", "JetBrains Mono", Menlo, monospace';

export class ScopesView {
  constructor(dispCanvas, phaseCanvas, { onScrub, onCurveBendStart, onCurveBend, onCurveBendEnd }) {
    this.dispCanvas = dispCanvas;
    this.phaseCanvas = phaseCanvas;
    this.onScrub = onScrub;
    this.onCurveBendStart = onCurveBendStart;
    this.onCurveBend = onCurveBend;
    this.onCurveBendEnd = onCurveBendEnd;
    this.scrubbing = false;
    this.bending = false;
    this.hoverHandle = false;
    this.hoverPos = null;
    this.lastHorizon = 0.85;
    this.lastPlot = { minY: -0.08, maxY: 1.24, width: 420, height: 210 };
    this.bendStartHorizon = null;
    this.bendStartPlot = null;
    this.peakHandle = null;
    this.lastSimulation = null;
    this.lastCompareEnabled = true;
    this.dispPad = { left: 36, right: 16, top: 18, bottom: 26 };

    this._bindScrub();
  }

  _hitPeakHandle(clientX, clientY) {
    if (!this.peakHandle) return false;
    const rect = this.dispCanvas.getBoundingClientRect();
    const x = clientX - rect.left;
    const y = clientY - rect.top;
    return Math.hypot(x - this.peakHandle.x, y - this.peakHandle.y) <= 15;
  }

  _bendFromPointer(clientX, clientY) {
    const rect = this.dispCanvas.getBoundingClientRect();
    const x = clientX - rect.left;
    const y = clientY - rect.top;
    const pad = this.dispPad;
    const plotW = Math.max(40, rect.width - pad.left - pad.right);
    const plotH = Math.max(40, rect.height - pad.top - pad.bottom);

    const horizon = this.bendStartHorizon ?? this.lastHorizon;
    const tAt = ((x - pad.left) / plotW) * horizon;
    const { minY, maxY } = this.bendStartPlot ?? this.lastPlot;
    const ySpan = Math.max(0.5, maxY - minY);
    const yVal = minY + (1 - (y - pad.top) / plotH) * ySpan;

    // Map dragged peak coordinates smoothly to perceptual [duration, bounce]
    const overshoot = yVal - 1.0;
    const duration = Math.max(0.10, Math.min(2.20, tAt * 1.38));
    const bounce = Math.max(-0.55, Math.min(0.85, overshoot <= 0.005 ? (overshoot * 2.2) : Math.sqrt(overshoot) * 1.32));
    this.onCurveBend?.({ duration: Number(duration.toFixed(2)), bounce: Number(bounce.toFixed(2)) });
  }

  _bindScrub() {
    const scrubFromEvent = (e) => {
      const rect = this.dispCanvas.getBoundingClientRect();
      const plotW = Math.max(1, rect.width - this.dispPad.left - this.dispPad.right);
      const frac = Math.max(0, Math.min(1, (e.clientX - rect.left - this.dispPad.left) / plotW));
      this.onScrub?.(frac * this.lastHorizon);
    };

    this.dispCanvas.addEventListener('pointerdown', (e) => {
      if (e.button !== 0 && e.pointerType === 'mouse') return;
      this.dispCanvas.setPointerCapture(e.pointerId);
      if (this.onCurveBend && this._hitPeakHandle(e.clientX, e.clientY)) {
        this.bending = true;
        this.bendStartHorizon = this.lastHorizon;
        this.bendStartPlot = { ...this.lastPlot };
        this.dispCanvas.style.cursor = 'grabbing';
        this.onCurveBendStart?.();
        this._bendFromPointer(e.clientX, e.clientY);
        return;
      }
      this.scrubbing = true;
      scrubFromEvent(e);
    });

    this.dispCanvas.addEventListener('pointermove', (e) => {
      const rect = this.dispCanvas.getBoundingClientRect();
      const lx = e.clientX - rect.left;
      const ly = e.clientY - rect.top;

      if (this.bending) {
        this._bendFromPointer(e.clientX, e.clientY);
        return;
      }
      if (this.scrubbing) {
        scrubFromEvent(e);
        return;
      }

      const overHandle = Boolean(this.onCurveBend && this._hitPeakHandle(e.clientX, e.clientY));
      this.hoverHandle = overHandle;
      this.dispCanvas.style.cursor = overHandle ? 'grab' : 'ew-resize';
      this.hoverPos = { x: lx, y: ly };
      if (this.lastSimulation) {
        this._renderDisplacement(this.lastSimulation, this.lastCompareEnabled);
      }
    });

    this.dispCanvas.addEventListener('pointerleave', () => {
      if (this.bending || this.scrubbing) return;
      this.hoverPos = null;
      this.hoverHandle = false;
      this.dispCanvas.style.cursor = 'ew-resize';
      if (this.lastSimulation) {
        this._renderDisplacement(this.lastSimulation, this.lastCompareEnabled);
      }
    });

    const end = (e) => {
      if (this.bending) {
        this.bending = false;
        this.bendStartHorizon = null;
        this.bendStartPlot = null;
        this.dispCanvas.style.cursor = this.hoverHandle ? 'grab' : 'ew-resize';
        this.onCurveBendEnd?.();
      }
      if (this.scrubbing) {
        this.scrubbing = false;
      }
      try {
        this.dispCanvas.releasePointerCapture(e.pointerId);
      } catch {
        // ignore
      }
    };
    this.dispCanvas.addEventListener('pointerup', end);
    this.dispCanvas.addEventListener('pointercancel', end);
  }

  render({ simulation, compareEnabled }) {
    this.lastHorizon = simulation.horizon;
    this.lastSimulation = simulation;
    this.lastCompareEnabled = compareEnabled;
    this._renderDisplacement(simulation, compareEnabled);
    this._renderPhase(simulation, compareEnabled);
  }

  _renderDisplacement(simulation, compareEnabled) {
    const { ctx, width, height } = resizeHiDPICanvas(this.dispCanvas);
    const pal = getCanvasPalette();
    const pad = this.dispPad;
    const plotW = Math.max(40, width - pad.left - pad.right);
    const plotH = Math.max(40, height - pad.top - pad.bottom);

    ctx.clearRect(0, 0, width, height);
    ctx.fillStyle = pal.bg;
    ctx.fillRect(0, 0, width, height);

    const horizon = simulation.horizon;
    const samplesA = sampleCurve(simulation.paramsA, { horizon, steps: 180 });
    const samplesB = sampleCurve(simulation.paramsB, { horizon, steps: 180 });
    const metricsA = analyzeSpring(simulation.paramsA);

    let minY = -0.08;
    let maxY = 1.24;
    for (const s of samplesA) {
      minY = Math.min(minY, s.position - 0.06);
      maxY = Math.max(maxY, s.position + 0.10);
    }
    if (compareEnabled) {
      for (const s of samplesB) {
        minY = Math.min(minY, s.position - 0.06);
        maxY = Math.max(maxY, s.position + 0.10);
      }
    }
    this.lastPlot = { minY, maxY, width, height };
    const ySpan = Math.max(0.5, maxY - minY);
    const xAt = (t) => pad.left + (t / horizon) * plotW;
    const yAt = (val) => pad.top + plotH - ((val - minY) / ySpan) * plotH;

    // Horizontal hairlines (0.0, 1.0 target)
    for (const yv of [0.0, 1.0]) {
      const py = Math.round(yAt(yv)) + 0.5;
      ctx.beginPath();
      if (yv === 1.0) {
        ctx.strokeStyle = pal.gridStrong;
        ctx.setLineDash([4, 4]);
      } else {
        ctx.strokeStyle = pal.grid;
        ctx.setLineDash([]);
      }
      ctx.lineWidth = 1;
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

    // Vertical time ticks
    const tCols = plotW < 260 ? 3 : 4;
    for (let i = 0; i <= tCols; i++) {
      const t = (horizon * i) / tCols;
      const px = Math.round(xAt(t)) + 0.5;
      ctx.beginPath();
      ctx.strokeStyle = pal.grid;
      ctx.lineWidth = 1;
      ctx.moveTo(px, pad.top);
      ctx.lineTo(px, height - pad.bottom);
      ctx.stroke();

      ctx.fillStyle = pal.textMuted;
      ctx.font = `500 10px ${MONO_FONT}`;
      ctx.textAlign = i === 0 ? 'left' : i === tCols ? 'right' : 'center';
      ctx.textBaseline = 'top';
      ctx.fillText(`${Math.round(t * 1000)}ms`, px, height - pad.bottom + 7);
    }

    // Flat subtle fill under curve A (zero gradient!)
    ctx.beginPath();
    ctx.moveTo(xAt(0), yAt(0));
    for (const s of samplesA) {
      ctx.lineTo(xAt(s.time), yAt(s.position));
    }
    ctx.lineTo(xAt(horizon), yAt(0));
    ctx.closePath();
    ctx.fillStyle = pal.curveAFill;
    ctx.fill();

    // Curve B (dashed blue)
    if (compareEnabled) {
      ctx.beginPath();
      ctx.setLineDash([4, 4]);
      ctx.strokeStyle = pal.curveB;
      ctx.lineWidth = 1.6;
      samplesB.forEach((s, i) => {
        const px = xAt(s.time);
        const py = yAt(s.position);
        if (i === 0) ctx.moveTo(px, py);
        else ctx.lineTo(px, py);
      });
      ctx.stroke();
      ctx.setLineDash([]);
    }

    // Curve A (solid ink)
    ctx.beginPath();
    ctx.strokeStyle = pal.curveA;
    ctx.lineWidth = 2;
    ctx.lineJoin = 'round';
    samplesA.forEach((s, i) => {
      const px = xAt(s.time);
      const py = yAt(s.position);
      if (i === 0) ctx.moveTo(px, py);
      else ctx.lineTo(px, py);
    });
    ctx.stroke();

    // Detent crossing dots on target line
    for (const ct of metricsA.zeroCrossingTimes) {
      if (ct <= horizon) {
        ctx.beginPath();
        ctx.arc(xAt(ct), yAt(1.0), 2.5, 0, Math.PI * 2);
        ctx.fillStyle = pal.curveA;
        ctx.fill();
      }
    }

    // Peak overshoot pill & draggable curve-bend handle
    const hasPeak = metricsA.peakOvershootPercent > 0.3 && metricsA.peakOvershootTime <= horizon;
    if (hasPeak) {
      const peakX = xAt(metricsA.peakOvershootTime);
      const peakY = yAt(1.0 + metricsA.peakOvershootPercent / 100.0);
      this.peakHandle = { x: peakX, y: peakY, duration: simulation.paramsA.duration, bounce: simulation.paramsA.bounce };

      if (this.hoverHandle || this.bending) {
        ctx.beginPath();
        ctx.arc(peakX, peakY, 9, 0, Math.PI * 2);
        ctx.fillStyle = pal.curveAFill;
        ctx.fill();
        ctx.lineWidth = 1.25;
        ctx.strokeStyle = pal.curveB;
        ctx.stroke();
      }

      ctx.beginPath();
      ctx.arc(peakX, peakY, this.bending || this.hoverHandle ? 4.4 : 3.4, 0, Math.PI * 2);
      ctx.fillStyle = this.bending ? pal.curveB : pal.curveA;
      ctx.fill();
      ctx.lineWidth = 1.25;
      ctx.strokeStyle = pal.bg;
      ctx.stroke();

      const pillText = `peak +${metricsA.peakOvershootPercent.toFixed(2)}% @ ${Math.round(metricsA.peakOvershootTime * 1000)}ms`;
      ctx.font = `500 10px ${MONO_FONT}`;
      const tw = ctx.measureText(pillText).width;
      const pw = tw + 12;
      const ph = 18;
      const boxX = Math.max(pad.left + 2, Math.min(width - pad.right - pw - 2, peakX - pw / 2));
      const boxY = Math.max(4, peakY - ph - 9);
      drawRoundedRect(ctx, boxX, boxY, pw, ph, 5);
      ctx.fillStyle = pal.pillBg;
      ctx.fill();
      ctx.fillStyle = pal.pillText;
      ctx.textAlign = 'center';
      ctx.textBaseline = 'middle';
      ctx.fillText(pillText, boxX + pw / 2, boxY + ph / 2 + 0.5);
    } else {
      const handleT = Math.min(horizon * 0.72, simulation.paramsA.duration * 0.65);
      const idx = Math.min(samplesA.length - 1, Math.max(0, Math.round((handleT / horizon) * (samplesA.length - 1))));
      const hs = samplesA[idx];
      const hx = xAt(hs.time);
      const hy = yAt(hs.position);
      this.peakHandle = { x: hx, y: hy, duration: simulation.paramsA.duration, bounce: simulation.paramsA.bounce };

      ctx.beginPath();
      ctx.arc(hx, hy, this.hoverHandle || this.bending ? 8.5 : 5.5, 0, Math.PI * 2);
      ctx.fillStyle = pal.curveAFill;
      ctx.fill();
      ctx.lineWidth = 1.25;
      ctx.strokeStyle = this.hoverHandle || this.bending ? pal.curveB : pal.gridStrong;
      ctx.stroke();

      ctx.beginPath();
      ctx.arc(hx, hy, 3.2, 0, Math.PI * 2);
      ctx.fillStyle = this.bending ? pal.curveB : pal.curveA;
      ctx.fill();
    }

    // Playhead scrubber line
    const scrubT = Math.max(0, Math.min(horizon, simulation.scrubTime));
    const sx = xAt(scrubT);
    ctx.beginPath();
    ctx.strokeStyle = pal.axis;
    ctx.lineWidth = 1;
    ctx.moveTo(sx, pad.top);
    ctx.lineTo(sx, height - pad.bottom);
    ctx.stroke();

    // Dot at active position on curve A
    const nearestIdx = Math.min(samplesA.length - 1, Math.round((scrubT / horizon) * (samplesA.length - 1)));
    const dotA = samplesA[nearestIdx];
    ctx.beginPath();
    ctx.arc(sx, yAt(dotA.position), 4, 0, Math.PI * 2);
    ctx.fillStyle = pal.curveA;
    ctx.fill();
    ctx.lineWidth = 1.5;
    ctx.strokeStyle = pal.bg;
    ctx.stroke();

    // Crisp hover inspection hairline + readout pill
    if (this.hoverPos && !this.bending && !this.scrubbing) {
      const hFrac = Math.max(0, Math.min(1, (this.hoverPos.x - pad.left) / plotW));
      if (this.hoverPos.x >= pad.left && this.hoverPos.x <= width - pad.right && this.hoverPos.y >= pad.top && this.hoverPos.y <= height - pad.bottom) {
        const hIdx = Math.min(samplesA.length - 1, Math.round(hFrac * (samplesA.length - 1)));
        const hs = samplesA[hIdx];
        const hx = Math.round(xAt(hs.time)) + 0.5;
        ctx.save();
        ctx.strokeStyle = pal.gridStrong;
        ctx.setLineDash([2, 2]);
        ctx.beginPath();
        ctx.moveTo(hx, pad.top);
        ctx.lineTo(hx, height - pad.bottom);
        ctx.stroke();
        ctx.setLineDash([]);

        const vSign = hs.velocity >= 0 ? '+' : '';
        const hLabel = this.hoverHandle
          ? 'Drag to bend curve'
          : `t ${Math.round(hs.time * 1000)}ms · x ${hs.position.toFixed(2)} · v ${vSign}${hs.velocity.toFixed(2)}`;
        ctx.font = `500 9.5px ${MONO_FONT}`;
        const hw = ctx.measureText(hLabel).width + 10;
        const hh = 16;
        const hbx = Math.max(pad.left + 2, Math.min(width - pad.right - hw - 2, hx - hw / 2));
        const hby = height - pad.bottom - hh - 4;
        drawRoundedRect(ctx, hbx, hby, hw, hh, 4);
        ctx.fillStyle = pal.surface;
        ctx.fill();
        ctx.lineWidth = 1;
        ctx.strokeStyle = pal.gridStrong;
        ctx.stroke();
        ctx.fillStyle = pal.text;
        ctx.textAlign = 'center';
        ctx.textBaseline = 'middle';
        ctx.fillText(hLabel, hbx + hw / 2, hby + hh / 2 + 0.5);
        ctx.restore();
      }
    }
  }

  _renderPhase(simulation, compareEnabled) {
    const { ctx, width, height } = resizeHiDPICanvas(this.phaseCanvas);
    const pal = getCanvasPalette();
    const pad = { left: 26, right: 20, top: 20, bottom: 26 };
    const plotW = Math.max(40, width - pad.left - pad.right);
    const plotH = Math.max(40, height - pad.top - pad.bottom);

    ctx.clearRect(0, 0, width, height);
    ctx.fillStyle = pal.bg;
    ctx.fillRect(0, 0, width, height);

    const horizon = simulation.horizon;
    const samplesA = sampleCurve(simulation.paramsA, { horizon, steps: 180 });
    const samplesB = sampleCurve(simulation.paramsB, { horizon, steps: 180 });

    let maxAbsV = 3.2;
    let minX = -0.18;
    let maxX = 1.32;
    for (const s of samplesA) {
      maxAbsV = Math.max(maxAbsV, Math.abs(s.velocity) * 1.15);
      minX = Math.min(minX, s.position - 0.12);
      maxX = Math.max(maxX, s.position + 0.12);
    }
    if (compareEnabled) {
      for (const s of samplesB) {
        maxAbsV = Math.max(maxAbsV, Math.abs(s.velocity) * 1.15);
      }
    }
    for (const pt of simulation.phaseTrailA) {
      maxAbsV = Math.max(maxAbsV, Math.abs(pt.v) * 1.1);
      minX = Math.min(minX, pt.x - 0.1);
      maxX = Math.max(maxX, pt.x + 0.1);
    }

    const xSpan = Math.max(0.8, maxX - minX);
    const pxAt = (x) => pad.left + ((x - minX) / xSpan) * plotW;
    const pyAt = (v) => pad.top + plotH / 2 - (v / maxAbsV) * (plotH / 2);

    // Subtle concentric target attractor rings around (1, 0)
    const restX = pxAt(1.0);
    const restY = pyAt(0.0);
    const maxR = Math.min(plotW, plotH) * 0.44;
    ctx.strokeStyle = pal.grid;
    ctx.lineWidth = 1;
    ctx.setLineDash([2, 3]);
    for (const f of [0.33, 0.66, 1.0]) {
      ctx.beginPath();
      ctx.arc(restX, restY, maxR * f, 0, Math.PI * 2);
      ctx.stroke();
    }
    ctx.setLineDash([]);

    // Axes lines
    ctx.strokeStyle = pal.gridStrong;
    ctx.beginPath();
    ctx.moveTo(pad.left, Math.round(restY) + 0.5);
    ctx.lineTo(width - pad.right, Math.round(restY) + 0.5);
    ctx.moveTo(Math.round(restX) + 0.5, pad.top);
    ctx.lineTo(Math.round(restX) + 0.5, height - pad.bottom);
    ctx.stroke();

    // Axis labels
    ctx.fillStyle = pal.textMuted;
    ctx.font = `500 10px ${MONO_FONT}`;
    ctx.textAlign = 'left';
    ctx.textBaseline = 'top';
    ctx.fillText('x = 0', pxAt(0) + 2, restY + 6);
    ctx.textAlign = 'right';
    ctx.fillText('rest (1, 0)', restX - 4, restY + 6);
    ctx.textAlign = 'center';
    ctx.fillText('+v velocity', restX, 5);

    // Static reference orbit B
    if (compareEnabled) {
      ctx.beginPath();
      ctx.setLineDash([4, 4]);
      ctx.strokeStyle = pal.curveB;
      ctx.lineWidth = 1.4;
      samplesB.forEach((s, i) => {
        const px = pxAt(s.position);
        const py = pyAt(s.velocity);
        if (i === 0) ctx.moveTo(px, py);
        else ctx.lineTo(px, py);
      });
      ctx.stroke();
      ctx.setLineDash([]);
    }

    // Static reference orbit A
    ctx.beginPath();
    ctx.strokeStyle = pal.curveA;
    ctx.globalAlpha = simulation.phaseTrailA.length > 1 ? 0.25 : 0.9;
    ctx.lineWidth = simulation.phaseTrailA.length > 1 ? 1.4 : 2;
    samplesA.forEach((s, i) => {
      const px = pxAt(s.position);
      const py = pyAt(s.velocity);
      if (i === 0) ctx.moveTo(px, py);
      else ctx.lineTo(px, py);
    });
    ctx.stroke();
    ctx.globalAlpha = 1;

    // Live mid-flight interruption trail (highlights C¹ velocity kink!)
    if (simulation.phaseTrailA.length > 1) {
      ctx.beginPath();
      ctx.strokeStyle = simulation.interruptCount > 0 ? pal.trail : pal.curveA;
      ctx.lineWidth = 2.2;
      ctx.lineJoin = 'round';
      simulation.phaseTrailA.forEach((pt, i) => {
        const px = pxAt(pt.x);
        const py = pyAt(pt.v);
        if (i === 0) ctx.moveTo(px, py);
        else ctx.lineTo(px, py);
      });
      ctx.stroke();

      // Mark exact C¹ interruption kink nodes
      for (const pt of simulation.phaseTrailA) {
        if (pt.interrupted) {
          ctx.beginPath();
          ctx.arc(pxAt(pt.x), pyAt(pt.v), 3.6, 0, Math.PI * 2);
          ctx.fillStyle = pal.trail;
          ctx.fill();
          ctx.lineWidth = 1.5;
          ctx.strokeStyle = pal.bg;
          ctx.stroke();
        }
      }
    }

    // Active state marker
    const curX = pxAt(simulation.springA.x);
    const curY = pyAt(simulation.springA.v);
    ctx.beginPath();
    ctx.arc(curX, curY, 4.5, 0, Math.PI * 2);
    ctx.fillStyle = simulation.interruptCount > 0 ? pal.trail : pal.curveA;
    ctx.fill();
    ctx.lineWidth = 1.5;
    ctx.strokeStyle = pal.bg;
    ctx.stroke();

    // Rest dot
    ctx.beginPath();
    ctx.arc(restX, restY, 3, 0, Math.PI * 2);
    ctx.fillStyle = pal.curveB;
    ctx.fill();
  }
}
