import { getCanvasPalette, resizeHiDPICanvas, drawRoundedRect, truncateLabel } from './theme.js';

const PENDULUM_ANGLE_RAD = (35.0 * Math.PI) / 180.0;
const MONO_FONT = 'ui-monospace, "SF Mono", "JetBrains Mono", Menlo, monospace';
const SANS_FONT = '-apple-system, BlinkMacSystemFont, "SF Pro Text", "Inter", system-ui, sans-serif';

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
    const rulerY = height - 24;
    const laneAY = compareEnabled ? height * 0.34 : height * 0.44;
    const laneBY = height * 0.66;

    // Sparse ticks on compact containers to avoid label collision
    const ticks = spanForOne < 260 ? [0, 0.5, 1.0] : [0, 0.25, 0.5, 0.75, 1.0, 1.2];

    ctx.lineWidth = 1;
    for (const t of ticks) {
      const tx = Math.round(xAt(t)) + 0.5;
      if (tx < 12 || tx > width - 12) continue;
      ctx.beginPath();
      if (t === 1.0) {
        ctx.strokeStyle = pal.curveB;
        ctx.setLineDash([4, 4]);
      } else {
        ctx.strokeStyle = pal.grid;
        ctx.setLineDash([]);
      }
      ctx.moveTo(tx, 10);
      ctx.lineTo(tx, rulerY);
      ctx.stroke();

      ctx.setLineDash([]);
      ctx.fillStyle = t === 1.0 ? pal.curveB : pal.textMuted;
      ctx.font = `${t === 1.0 ? '600' : '500'} 10px ${MONO_FONT}`;
      ctx.textAlign = 'center';
      ctx.textBaseline = 'top';
      const label = t === 1.0 && spanForOne >= 220 ? '1.00 target' : t.toFixed(2);
      ctx.fillText(label, tx, rulerY + 6);
    }

    // Horizontal guide rails
    ctx.setLineDash([]);
    ctx.strokeStyle = pal.gridStrong;
    ctx.lineWidth = 1;
    ctx.beginPath();
    ctx.moveTo(16, Math.round(rulerY) + 0.5);
    ctx.lineTo(width - 16, Math.round(rulerY) + 0.5);
    ctx.stroke();

    // Travel rails
    ctx.strokeStyle = pal.grid;
    ctx.beginPath();
    ctx.moveTo(xAt(0), laneAY);
    ctx.lineTo(xAt(1.0), laneAY);
    ctx.stroke();

    if (compareEnabled) {
      ctx.setLineDash([3, 3]);
      ctx.strokeStyle = pal.curveB;
      ctx.globalAlpha = 0.25;
      ctx.beginPath();
      ctx.moveTo(xAt(0), laneBY);
      ctx.lineTo(xAt(1.0), laneBY);
      ctx.stroke();
      ctx.globalAlpha = 1;
      ctx.setLineDash([]);
    }

    // Render B (Ghost) behind A
    if (compareEnabled) {
      this._drawSpecimen(ctx, {
        cx: xAt(simulation.springB.x),
        cy: laneBY,
        x: simulation.springB.x,
        v: simulation.springB.v,
        name: `B · ${truncateLabel(nameB, 14)}`,
        idiom,
        isPrimary: false,
        pal,
        maxW: width,
      });
    }

    // Render A (Primary)
    this._drawSpecimen(ctx, {
      cx: xAt(simulation.springA.x),
      cy: laneAY,
      x: simulation.springA.x,
      v: simulation.springA.v,
      name: `A · ${truncateLabel(nameA, 14)}`,
      idiom,
      isPrimary: true,
      pal,
      maxW: width,
    });
  }

  _drawSpecimen(ctx, { cx, cy, x, v, name, idiom, isPrimary, pal, maxW }) {
    const compact = maxW < 440;
    const rawName = name.replace(/^[AB] · /, '');
    const prefix = name.startsWith('B ') ? 'B · ' : 'A · ';
    const dispName = compact ? `${prefix}${truncateLabel(rawName, 16)}` : name;
    let w = compact ? 150 : 176;
    let h = 42;
    let r = 8;

    if (idiom === 'sheet') {
      w = compact ? 154 : 182;
      h = 46;
      r = 11;
    } else if (idiom === 'drawer') {
      w = compact ? 142 : 162;
      h = 48;
      r = 6;
    } else if (idiom === 'pill') {
      const stretch = Math.min(28, Math.abs(v) * 2.8);
      w = (compact ? 132 : 152) + stretch;
      h = Math.max(30, 36 - stretch * 0.14);
      r = h / 2;
    }

    const halfW = w / 2;
    const drawX = Math.max(10, Math.min(maxW - w - 10, cx - halfW));
    const drawY = cy - h / 2;

    // Position marker pin centered strictly on true physics coordinate cx
    ctx.strokeStyle = isPrimary ? pal.curveA : pal.curveB;
    ctx.lineWidth = 1.5;
    ctx.beginPath();
    ctx.moveTo(cx, drawY - 5);
    ctx.lineTo(cx, drawY);
    ctx.stroke();

    // Opaque flat specimen body
    drawRoundedRect(ctx, drawX, drawY, w, h, r);
    ctx.fillStyle = isPrimary ? pal.specimenABg : pal.specimenBBg;
    ctx.fill();
    ctx.lineWidth = isPrimary ? 1 : 1.25;
    ctx.strokeStyle = isPrimary ? pal.specimenABg : pal.specimenBBorder;
    ctx.stroke();

    // Subtle sheet grabber / drawer edge bar
    if (idiom === 'sheet') {
      drawRoundedRect(ctx, drawX + w / 2 - 14, drawY + 4, 28, 3, 1.5);
      ctx.fillStyle = isPrimary ? pal.specimenAFg : pal.curveB;
      ctx.globalAlpha = 0.28;
      ctx.fill();
      ctx.globalAlpha = 1;
    } else if (idiom === 'drawer') {
      ctx.fillStyle = isPrimary ? pal.specimenAFg : pal.curveB;
      ctx.globalAlpha = 0.25;
      ctx.fillRect(drawX + w - 5, drawY + 8, 2.5, h - 16);
      ctx.globalAlpha = 1;
    }

    // Single-line crisp label & tabular live readout
    const padX = idiom === 'pill' ? 14 : 10;
    const fg = isPrimary ? pal.specimenAFg : pal.specimenBText;
    ctx.fillStyle = fg;
    ctx.globalAlpha = isPrimary ? 0.72 : 0.9;
    ctx.font = `600 10px ${SANS_FONT}`;
    ctx.textAlign = 'left';
    ctx.textBaseline = 'top';
    ctx.fillText(dispName, drawX + padX, drawY + (idiom === 'sheet' ? 10 : 7));

    if (!compact) {
      ctx.globalAlpha = isPrimary ? 0.65 : 0.8;
      ctx.font = `500 9.5px ${MONO_FONT}`;
      ctx.textAlign = 'right';
      ctx.fillText(idiom, drawX + w - padX, drawY + (idiom === 'sheet' ? 10 : 7));
    }

    ctx.globalAlpha = 1;
    ctx.font = `600 11px ${MONO_FONT}`;
    ctx.textAlign = 'left';
    ctx.textBaseline = 'bottom';
    ctx.fillText(`x ${x.toFixed(3)}`, drawX + padX, drawY + h - (idiom === 'pill' ? 5 : 7));

    ctx.globalAlpha = isPrimary ? 0.78 : 0.9;
    ctx.font = `500 10.5px ${MONO_FONT}`;
    ctx.textAlign = 'right';
    const vSign = v >= 0 ? '+' : '';
    ctx.fillText(`v ${vSign}${v.toFixed(2)}`, drawX + w - padX, drawY + h - (idiom === 'pill' ? 5 : 7));
    ctx.globalAlpha = 1;
  }

  _renderPendulum(ctx, width, height, pal, { simulation, nameA, nameB, compareEnabled }) {
    const pivotX = width / 2;
    const pivotY = 20;
    const armLen = Math.min(height - 54, 118);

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
