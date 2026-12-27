import { getCanvasPalette, resizeHiDPICanvas, truncateLabel } from './theme.js';

const PENDULUM_ANGLE_RAD = (35.0 * Math.PI) / 180.0;
const MONO_FONT = 'ui-monospace, "SF Mono", "JetBrains Mono", Menlo, monospace';

export class TrackView {
  constructor(canvas, { onTrigger, onDragStart, onDragMove, onDragEnd }) {
    this.canvas = canvas;
    this.onTrigger = onTrigger;
    this.onDragStart = onDragStart;
    this.onDragMove = onDragMove;
    this.onDragEnd = onDragEnd;

    this.dragging = false;
    this.pointerMoved = false;
    this.dragStartX = 0;
    this.lastMoveTime = 0;
    this.lastNormX = 0;
    this.metrics = { padX: 32, span: 300, width: 600, height: 172 };

    this._bindEvents();
  }

  _bindEvents() {
    this.canvas.addEventListener('pointerdown', (e) => {
      if (e.button !== 0 && e.pointerType === 'mouse') return;
      this.canvas.setPointerCapture(e.pointerId);
      this.dragging = true;
      this.pointerMoved = false;
      this.dragStartX = e.clientX;
      this.lastMoveTime = performance.now();
      const nx = this._clientXToNorm(e.clientX);
      this.lastNormX = nx;
    });

    this.canvas.addEventListener('pointermove', (e) => {
      if (!this.dragging) return;
      const dist = Math.abs(e.clientX - this.dragStartX);
      if (!this.pointerMoved && dist > 4) {
        this.pointerMoved = true;
        this.onDragStart?.(this._clientXToNorm(e.clientX));
      }
      if (!this.pointerMoved) return;
      const now = performance.now();
      const dt = Math.max(0.004, (now - this.lastMoveTime) / 1000);
      this.lastMoveTime = now;
      const nx = this._clientXToNorm(e.clientX);
      this.lastNormX = nx;
      this.onDragMove?.(nx, dt);
    });

    const finish = (e) => {
      if (!this.dragging) return;
      this.dragging = false;
      try {
        this.canvas.releasePointerCapture(e.pointerId);
      } catch {
        // ignore if already released
      }
      if (this.pointerMoved) {
        this.onDragEnd?.(this.lastNormX);
      } else {
        this.onTrigger?.();
      }
    };

    this.canvas.addEventListener('pointerup', finish);
    this.canvas.addEventListener('pointercancel', finish);
  }

  _clientXToNorm(clientX) {
    const rect = this.canvas.getBoundingClientRect();
    const x = clientX - rect.left;
    const { originX, spanForOne } = this._getScale(rect.width);
    return Math.max(-0.2, Math.min(1.25, (x - originX) / Math.max(1, spanForOne)));
  }

  _getScale(width) {
    const padLeft = Math.max(24, Math.min(48, width * 0.065));
    const padRight = Math.max(28, Math.min(64, width * 0.10));
    const usable = Math.max(120, width - padLeft - padRight);
    const originX = padLeft;
    const spanForOne = usable * 0.78;
    return { originX, spanForOne, maxX: width - padRight };
  }

  render({ simulation, nameA, nameB, compareEnabled, idiom }) {
    const { ctx, width, height } = resizeHiDPICanvas(this.canvas);
    const pal = getCanvasPalette();

    ctx.clearRect(0, 0, width, height);
    ctx.fillStyle = pal.bg;
    ctx.fillRect(0, 0, width, height);

    if (idiom === 'pendulum') {
      this._renderPendulum(ctx, width, height, pal, { simulation, nameA, nameB, compareEnabled });
      return;
    }

    const { originX, spanForOne } = this._getScale(width);
    const xAt = (val) => originX + val * spanForOne;
    const axisY = Math.round(height * 0.44) + 0.5;

    // Calibrated Vernier tick scale
    const ticks = spanForOne < 260 ? [0, 0.5, 1.0] : [0, 0.25, 0.5, 0.75, 1.0, 1.2];

    ctx.strokeStyle = pal.gridStrong;
    ctx.lineWidth = 1;
    ctx.beginPath();
    ctx.moveTo(14, axisY);
    ctx.lineTo(width - 14, axisY);
    ctx.stroke();

    // Subtle traveled range bar between 0 and springA.x
    const x0 = xAt(0);
    const xA = Math.max(10, Math.min(width - 10, xAt(simulation.springA.x)));
    ctx.strokeStyle = pal.curveA;
    ctx.globalAlpha = 0.22;
    ctx.lineWidth = 2;
    ctx.beginPath();
    ctx.moveTo(x0, axisY);
    ctx.lineTo(xA, axisY);
    ctx.stroke();
    ctx.globalAlpha = 1;

    ctx.lineWidth = 1;
    for (const t of ticks) {
      const tx = Math.round(xAt(t)) + 0.5;
      if (tx < 14 || tx > width - 14) continue;
      ctx.beginPath();
      if (t === 1.0) {
        ctx.strokeStyle = pal.curveB;
        ctx.setLineDash([2, 2]);
        ctx.moveTo(tx, 3);
        ctx.lineTo(tx, axisY + 6);
      } else {
        ctx.strokeStyle = pal.gridStrong;
        ctx.setLineDash([]);
        ctx.moveTo(tx, axisY - 4);
        ctx.lineTo(tx, axisY + 5);
      }
      ctx.stroke();

      ctx.setLineDash([]);
      ctx.fillStyle = t === 1.0 ? pal.curveB : pal.textMuted;
      ctx.font = `${t === 1.0 ? '600' : '500'} 9.5px ${MONO_FONT}`;
      ctx.textAlign = 'center';
      ctx.textBaseline = 'top';
      const label = t === 1.0 && spanForOne >= 220 ? '1.00 target' : t.toFixed(2);
      ctx.fillText(label, tx, axisY + 6);
    }

    // Caliper diamond needle helper
    const drawMarker = (val, isPrimary) => {
      const mx = Math.max(10, Math.min(width - 10, xAt(val)));
      const r = isPrimary ? 5.2 : 4.2;
      const color = isPrimary ? pal.curveA : pal.curveB;
      ctx.save();
      ctx.beginPath();
      ctx.moveTo(mx, axisY - r);
      ctx.lineTo(mx + r, axisY);
      ctx.lineTo(mx, axisY + r);
      ctx.lineTo(mx - r, axisY);
      ctx.closePath();
      ctx.fillStyle = isPrimary ? color : pal.bg;
      ctx.fill();
      ctx.lineWidth = isPrimary ? 1.5 : 1.75;
      ctx.strokeStyle = isPrimary ? pal.bg : color;
      ctx.stroke();

      // Tiny vertical hairline pin upward toward the simulated UI stage
      ctx.strokeStyle = color;
      ctx.lineWidth = isPrimary ? 1.5 : 1.25;
      ctx.beginPath();
      ctx.moveTo(mx, 2);
      ctx.lineTo(mx, axisY - r);
      ctx.stroke();
      ctx.restore();
    };

    if (compareEnabled) {
      drawMarker(simulation.springB.x, false);
    }
    drawMarker(simulation.springA.x, true);

    // Subtle left/right endpoint legend on wide screens
    if (width >= 560) {
      ctx.font = `500 9.5px ${MONO_FONT}`;
      ctx.textBaseline = 'top';
      ctx.textAlign = 'right';
      ctx.fillStyle = pal.textMuted;
      ctx.fillText(
        compareEnabled ? `A ${simulation.springA.x.toFixed(2)} · B ${simulation.springB.x.toFixed(2)}` : `A ${simulation.springA.x.toFixed(2)}`,
        width - 14,
        4
      );
    }
  }

  _renderPendulum(ctx, width, height, pal, { simulation, nameA, nameB, compareEnabled }) {
    const pivotX = width / 2;
    const pivotY = 22;
    const armLen = Math.min(height - 58, 168);

    // Angular reference arc (-35° to +35°)
    const arcR = armLen + 14;
    ctx.strokeStyle = pal.gridStrong;
    ctx.lineWidth = 1;
    ctx.beginPath();
    ctx.arc(pivotX, pivotY, arcR, Math.PI / 2 - PENDULUM_ANGLE_RAD - 0.14, Math.PI / 2 + PENDULUM_ANGLE_RAD + 0.14);
    ctx.stroke();

    const marks = [
      { frac: 0, label: '−35°', color: pal.textMuted },
      { frac: 0.5, label: '0°', color: pal.textMuted },
      { frac: 1, label: '+35° target', color: pal.curveB },
    ];

    for (const m of marks) {
      const ang = (m.frac * 2 - 1) * PENDULUM_ANGLE_RAD;
      const sx = pivotX + Math.sin(ang) * (arcR - 4);
      const sy = pivotY + Math.cos(ang) * (arcR - 4);
      const ex = pivotX + Math.sin(ang) * (arcR + 5);
      const ey = pivotY + Math.cos(ang) * (arcR + 5);

      ctx.strokeStyle = m.color;
      ctx.globalAlpha = m.frac === 1 ? 0.9 : 0.45;
      ctx.lineWidth = m.frac === 1 ? 1.5 : 1;
      ctx.beginPath();
      ctx.moveTo(sx, sy);
      ctx.lineTo(ex, ey);
      ctx.stroke();

      ctx.globalAlpha = 1;
      ctx.fillStyle = m.color;
      ctx.font = `${m.frac === 1 ? '600' : '500'} 10px ${MONO_FONT}`;
      ctx.textAlign = m.frac === 0 ? 'right' : m.frac === 1 ? 'left' : 'center';
      ctx.textBaseline = 'top';
      const lx = pivotX + Math.sin(ang) * (arcR + 10);
      const ly = pivotY + Math.cos(ang) * (arcR + 8);
      ctx.fillText(m.label, lx, ly);
    }

    const drawArm = (xVal, isPrimary) => {
      const ang = (xVal * 2 - 1) * PENDULUM_ANGLE_RAD;
      const bx = pivotX + Math.sin(ang) * armLen;
      const by = pivotY + Math.cos(ang) * armLen;

      ctx.strokeStyle = isPrimary ? pal.curveA : pal.curveB;
      ctx.lineWidth = isPrimary ? 2.2 : 1.5;
      if (!isPrimary) ctx.setLineDash([4, 4]);
      ctx.beginPath();
      ctx.moveTo(pivotX, pivotY);
      ctx.lineTo(bx, by);
      ctx.stroke();
      ctx.setLineDash([]);

      ctx.beginPath();
      ctx.arc(bx, by, isPrimary ? 11 : 9, 0, Math.PI * 2);
      ctx.fillStyle = isPrimary ? pal.specimenABg : pal.specimenBBg;
      ctx.fill();
      ctx.lineWidth = isPrimary ? 1.5 : 1.5;
      ctx.strokeStyle = isPrimary ? pal.specimenABg : pal.specimenBBorder;
      ctx.stroke();
    };

    if (compareEnabled) {
      drawArm(simulation.springB.x, false);
    }
    drawArm(simulation.springA.x, true);

    // Pivot jewel
    ctx.beginPath();
    ctx.arc(pivotX, pivotY, 4, 0, Math.PI * 2);
    ctx.fillStyle = pal.bg;
    ctx.fill();
    ctx.lineWidth = 2;
    ctx.strokeStyle = pal.curveA;
    ctx.stroke();

    // Crisp corner readouts
    ctx.font = `500 10.5px ${MONO_FONT}`;
    ctx.textAlign = 'left';
    ctx.textBaseline = 'top';
    ctx.fillStyle = pal.text;
    const degA = ((simulation.springA.x * 2 - 1) * 35).toFixed(1);
    ctx.fillText(`A · ${truncateLabel(nameA, 14)}  ${degA}°`, 14, 12);

    if (compareEnabled) {
      ctx.fillStyle = pal.curveB;
      ctx.textAlign = 'right';
      const degB = ((simulation.springB.x * 2 - 1) * 35).toFixed(1);
      ctx.fillText(`B · ${truncateLabel(nameB, 14)}  ${degB}°`, width - 14, 12);
    }
  }
}
