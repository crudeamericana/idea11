import { truncateLabel } from './theme.js';

const SVG_NS = 'http://www.w3.org/2000/svg';

function clamp(v, lo, hi) {
  return v < lo ? lo : v > hi ? hi : v;
}

function lerp(a, b, t) {
  return a + (b - a) * t;
}

function lerpRgb(c0, c1, t) {
  const k = clamp(t, 0, 1);
  return `rgb(${Math.round(lerp(c0[0], c1[0], k))}, ${Math.round(lerp(c0[1], c1[1], k))}, ${Math.round(lerp(c0[2], c1[2], k))})`;
}

function isDarkMode() {
  const meta = document.querySelector('meta[name="color-scheme"]');
  const scheme = meta?.content || 'light dark';
  const osDark =
    typeof window !== 'undefined' &&
    window.matchMedia &&
    window.matchMedia('(prefers-color-scheme: dark)').matches;
  return scheme === 'dark' || (scheme === 'light dark' && osDark);
}

function el(tag, className, text) {
  const node = document.createElement(tag);
  if (className) node.className = className;
  if (text !== undefined) node.textContent = text;
  return node;
}

function makeCheckSVG() {
  const svg = document.createElementNS(SVG_NS, 'svg');
  svg.setAttribute('viewBox', '0 0 12 12');
  svg.setAttribute('width', '10');
  svg.setAttribute('height', '10');
  svg.setAttribute('aria-hidden', 'true');
  const p = document.createElementNS(SVG_NS, 'path');
  p.setAttribute('d', 'M2.3 6.2 4.8 8.7 9.7 3.5');
  p.setAttribute('fill', 'none');
  p.setAttribute('stroke', 'currentColor');
  p.setAttribute('stroke-width', '1.8');
  p.setAttribute('stroke-linecap', 'round');
  p.setAttribute('stroke-linejoin', 'round');
  svg.appendChild(p);
  return svg;
}

function makeWaveformSVG() {
  const svg = document.createElementNS(SVG_NS, 'svg');
  svg.setAttribute('viewBox', '0 0 14 12');
  svg.setAttribute('width', '12');
  svg.setAttribute('height', '10');
  svg.setAttribute('aria-hidden', 'true');
  const bars = [
    { x: 1.5, y: 4, h: 4 },
    { x: 6, y: 1.5, h: 9 },
    { x: 10.5, y: 3.5, h: 5 },
  ];
  for (const b of bars) {
    const r = document.createElementNS(SVG_NS, 'rect');
    r.setAttribute('x', String(b.x));
    r.setAttribute('y', String(b.y));
    r.setAttribute('width', '2');
    r.setAttribute('height', String(b.h));
    r.setAttribute('rx', '1');
    r.setAttribute('fill', 'currentColor');
    svg.appendChild(r);
  }
  return svg;
}

function makePauseSVG() {
  const svg = document.createElementNS(SVG_NS, 'svg');
  svg.setAttribute('viewBox', '0 0 12 12');
  svg.setAttribute('width', '11');
  svg.setAttribute('height', '11');
  svg.setAttribute('aria-hidden', 'true');
  for (const x of [2.5, 7]) {
    const r = document.createElementNS(SVG_NS, 'rect');
    r.setAttribute('x', String(x));
    r.setAttribute('y', '2');
    r.setAttribute('width', '2.5');
    r.setAttribute('height', '8');
    r.setAttribute('rx', '0.8');
    r.setAttribute('fill', 'currentColor');
    svg.appendChild(r);
  }
  return svg;
}

function buildBayDOM(idiom, variant) {
  const isB = variant === 'B';
  if (idiom === 'card') {
    const stage = el('div', 'sim-card-stage');
    const slotStart = el('div', 'sim-card-slot sim-card-slot-start');
    const slotEnd = el('div', 'sim-card-slot sim-card-slot-end');
    const card = el('div', `sim-card${isB ? ' is-b' : ''}`);
    const badge = el('div', `sim-card-icon${isB ? ' is-b' : ''}`);
    badge.appendChild(makeCheckSVG());
    const textWrap = el('div', 'sim-card-copy');
    const topRow = el('div', 'sim-card-top');
    topRow.append(
      el('span', 'sim-card-title', 'Release v1.0'),
      el('span', 'sim-card-id mono', 'VER-14')
    );
    textWrap.append(topRow, el('div', 'sim-card-sub', 'Spring preview'));
    card.append(badge, textWrap);
    stage.append(slotStart, slotEnd, card);
    return { root: stage, card, stage };
  }

  if (idiom === 'switch') {
    const row = el('div', 'sim-settings-row');
    const left = el('div', 'sim-settings-copy');
    const title = el('div', 'sim-settings-title', 'Haptic Detents');
    const state = el('div', 'sim-settings-state mono', 'On');
    left.append(title, state);
    const track = el('div', `sim-switch-track${isB ? ' is-b' : ''}`);
    const thumb = el('div', 'sim-switch-thumb');
    track.appendChild(thumb);
    row.append(left, track);
    return { root: row, track, thumb, state };
  }

  if (idiom === 'sheet') {
    const frame = el('div', 'sim-device-frame');
    const bg = el('div', 'sim-device-bg');
    bg.append(
      el('div', 'sim-skeleton-title'),
      el('div', 'sim-skeleton-line w-85'),
      el('div', 'sim-skeleton-line w-65'),
      el('div', 'sim-skeleton-line w-75')
    );
    const scrim = el('div', 'sim-scrim');
    const sheet = el('div', 'sim-sheet');
    const grabber = el('div', 'sim-sheet-grabber');
    const header = el('div', 'sim-sheet-header');
    const doneBtn = el('span', `sim-sheet-done${isB ? ' is-b' : ''}`, 'Done');
    header.append(el('span', 'sim-sheet-title', 'Share Note'), doneBtn);
    const actions = el('div', 'sim-sheet-actions');
    actions.append(
      el('div', 'sim-sheet-row', 'Copy Link'),
      el('div', 'sim-sheet-row', 'AirDrop')
    );
    sheet.append(grabber, header, actions);
    frame.append(bg, scrim, sheet);
    return { root: frame, bg, scrim, sheet };
  }

  if (idiom === 'drawer') {
    const win = el('div', 'sim-window-frame');
    const titlebar = el('div', 'sim-win-titlebar');
    const dots = el('div', 'sim-win-dots');
    dots.append(el('span', 'sim-win-dot'), el('span', 'sim-win-dot'), el('span', 'sim-win-dot'));
    titlebar.append(dots, el('span', 'sim-win-label', 'Workspace'));
    const content = el('div', 'sim-win-content');
    const body = el('div', 'sim-win-main');
    body.append(
      el('div', 'sim-skeleton-title'),
      el('div', 'sim-skeleton-line w-85'),
      el('div', 'sim-skeleton-line w-75'),
      el('div', 'sim-skeleton-line w-55')
    );
    const scrim = el('div', 'sim-scrim');
    const drawer = el('div', `sim-drawer${isB ? ' is-b' : ''}`);
    const navLabels = ['Inbox', 'Today', 'Projects', 'Archive'];
    navLabels.forEach((lbl, idx) => {
      drawer.appendChild(el('div', `sim-drawer-item${idx === 0 ? ' active' : ''}`, lbl));
    });
    content.append(body, scrim, drawer);
    win.append(titlebar, content);
    return { root: win, scrim, drawer };
  }

  if (idiom === 'island') {
    const phone = el('div', 'sim-phone-frame');
    const statusBar = el('div', 'sim-phone-status');
    const time = el('span', 'sim-phone-time', '9:41');
    const sys = el('div', 'sim-phone-sys');
    const sig = el('span', 'sim-phone-signal');
    const bat = el('span', 'sim-phone-battery');
    sys.append(sig, bat);
    statusBar.append(time, sys);

    const island = el('div', 'sim-island');
    const compact = el('div', 'sim-island-compact');
    const liveDot = el('span', `sim-island-dot${isB ? ' is-b' : ''}`);
    const wave = el('span', `sim-island-wave${isB ? ' is-b' : ''}`);
    wave.appendChild(makeWaveformSVG());
    compact.append(liveDot, wave);

    const expanded = el('div', 'sim-island-expanded');
    const art = el('span', `sim-island-art${isB ? ' is-b' : ''}`);
    art.appendChild(makeWaveformSVG());
    const meta = el('div', 'sim-island-meta');
    const progBar = el('div', 'sim-island-progress-bar');
    const progFill = el('div', `sim-island-progress-fill${isB ? ' is-b' : ''}`);
    progBar.appendChild(progFill);
    meta.append(
      el('span', 'sim-island-title', 'Vernier Live'),
      el('span', 'sim-island-sub mono', '0:42 · Spring'),
      progBar
    );
    const pause = el('span', 'sim-island-pause');
    pause.appendChild(makePauseSVG());
    expanded.append(art, meta, pause);
    island.append(compact, expanded);

    const doc = el('div', 'sim-phone-doc');
    doc.append(
      el('div', 'sim-skeleton-title'),
      el('div', 'sim-skeleton-line w-85'),
      el('div', 'sim-skeleton-line w-65')
    );

    phone.append(statusBar, island, doc);
    return { root: phone, phone, statusBar, island, compact, expanded };
  }

  if (idiom === 'popover') {
    const frame = el('div', 'sim-popover-frame');
    const toolbar = el('div', 'sim-win-titlebar sim-popover-bar');
    toolbar.appendChild(el('span', 'sim-win-label', 'Notes'));
    const trigger = el('span', `sim-popover-trigger${isB ? ' is-b' : ''}`, 'Actions ▾');
    toolbar.appendChild(trigger);

    const doc = el('div', 'sim-popover-doc');
    doc.append(
      el('div', 'sim-skeleton-title'),
      el('div', 'sim-skeleton-line w-85'),
      el('div', 'sim-skeleton-line w-65')
    );

    const menu = el('div', `sim-popover-menu${isB ? ' is-b' : ''}`);
    menu.appendChild(el('div', 'sim-popover-caret'));
    const r1 = el('div', 'sim-popover-item is-accent', 'Duplicate');
    const r2 = el('div', 'sim-popover-item', 'Share Link');
    const r3 = el('div', 'sim-popover-item sim-popover-item-split');
    r3.append(el('span', '', 'Export Code'), el('span', 'sim-popover-kbd mono', '⌘C'));
    menu.append(r1, r2, r3);

    frame.append(toolbar, doc, menu);
    return { root: frame, trigger, menu };
  }

  // 'pill' — Segmented Control
  const wrap = el('div', 'sim-pill-wrap');
  const seg = el('div', 'sim-segmented');
  const thumb = el('div', `sim-pill-thumb${isB ? ' is-b' : ''}`);
  const lblDay = el('span', 'sim-seg-label', 'Day');
  lblDay.dataset.segTarget = '0';
  const lblWeek = el('span', 'sim-seg-label', 'Week');
  lblWeek.dataset.segTarget = '0.5';
  const lblMonth = el('span', 'sim-seg-label', 'Month');
  lblMonth.dataset.segTarget = '1';
  seg.append(thumb, lblDay, lblWeek, lblMonth);
  const caption = el('div', 'sim-pill-caption mono', 'Showing Month');
  wrap.append(seg, caption);
  return { root: wrap, thumb, lblDay, lblWeek, lblMonth, caption };
}

export class UIStageView {
  constructor(container, { onTrigger, onTarget, onDragStart, onDragMove, onDragEnd }) {
    this.container = container;
    this.onTrigger = onTrigger;
    this.onTarget = onTarget;
    this.onDragStart = onDragStart;
    this.onDragMove = onDragMove;
    this.onDragEnd = onDragEnd;

    this.currentIdiom = null;
    this.lastCompare = null;
    this.lastDark = null;
    this.lastSpringX = 0;

    this.bayWidthA = 320;
    this.bayWidthB = 320;
    this.cardWidthA = 196;
    this.cardWidthB = 196;
    this.phoneWidthA = 260;
    this.phoneWidthB = 260;

    this.dragging = false;
    this.pointerMoved = false;
    this.startX = 0;
    this.startY = 0;
    this.baseNorm = 0;
    this.lastNorm = 0;
    this.lastMoveTime = 0;

    this._buildShell();
    this._bindEvents();
    this._observeSize();
  }

  _buildShell() {
    this.grid = el('div', 'ui-stage-grid');

    this.bayA = el('div', 'ui-bay ui-bay-a');
    const hdrA = el('div', 'ui-bay-header');
    this.badgeA = el('span', 'ui-bay-badge is-a', 'A');
    this.nameElA = el('span', 'ui-bay-name', 'Detent Snap');
    this.readoutElA = el('span', 'ui-bay-readout mono', 'x 0.00 · v +0.00');
    hdrA.append(this.badgeA, this.nameElA, this.readoutElA);
    this.bodyA = el('div', 'ui-bay-body');
    this.bayA.append(hdrA, this.bodyA);

    this.bayB = el('div', 'ui-bay ui-bay-b');
    const hdrB = el('div', 'ui-bay-header');
    this.badgeB = el('span', 'ui-bay-badge is-b', 'B');
    this.nameElB = el('span', 'ui-bay-name', 'Apple Smooth');
    this.readoutElB = el('span', 'ui-bay-readout mono', 'x 0.00 · v +0.00');
    hdrB.append(this.badgeB, this.nameElB, this.readoutElB);
    this.bodyB = el('div', 'ui-bay-body');
    this.bayB.append(hdrB, this.bodyB);

    this.grid.append(this.bayA, this.bayB);
    this.container.replaceChildren(this.grid);
    this._refsA = null;
    this._refsB = null;
  }

  _observeSize() {
    if (typeof ResizeObserver === 'undefined') return;
    this._ro = new ResizeObserver(() => this._measure());
    this._ro.observe(this.container);
    this._ro.observe(this.bayA);
  }

  _measure() {
    this.containerWidth = this.container.clientWidth || 1000;
    const bodyPadX = 28; // .ui-bay-body padding: 12px 14px
    const wA = this._refsA?.stage?.clientWidth || Math.max(0, this.bodyA.clientWidth - bodyPadX);
    const wB = this._refsB?.stage?.clientWidth || Math.max(0, this.bodyB.clientWidth - bodyPadX);
    if (wA > 0) this.bayWidthA = wA;
    if (wB > 0) this.bayWidthB = wB;
    else if (wA > 0) this.bayWidthB = wA;

    if (this.currentIdiom === 'card') {
      const cA = this._refsA?.card?.offsetWidth || 0;
      const cB = this._refsB?.card?.offsetWidth || 0;
      if (cA > 0) this.cardWidthA = cA;
      if (cB > 0) this.cardWidthB = cB;
      else if (cA > 0) this.cardWidthB = cA;
    }

    if (this.currentIdiom === 'island') {
      const pA = this._refsA?.phone?.clientWidth || 0;
      const pB = this._refsB?.phone?.clientWidth || 0;
      if (pA > 0) this.phoneWidthA = pA;
      if (pB > 0) this.phoneWidthB = pB;
      else if (pA > 0) this.phoneWidthB = pA;
    }
  }

  _bindEvents() {
    this.pendingSegTarget = null;
    this.container.addEventListener('pointerdown', (e) => {
      if (e.button !== 0 && e.pointerType === 'mouse') return;
      const segEl = e.target instanceof Element ? e.target.closest('[data-seg-target]') : null;
      this.pendingSegTarget = segEl ? Number(segEl.dataset.segTarget) : null;
      try {
        this.container.setPointerCapture(e.pointerId);
      } catch {
        // ignore if unsupported
      }
      this.dragging = true;
      this.pointerMoved = false;
      this.startX = e.clientX;
      this.startY = e.clientY;
      this.baseNorm = this.lastSpringX;
      this.lastNorm = this.baseNorm;
      this.lastMoveTime = performance.now();
    });

    this.container.addEventListener('pointermove', (e) => {
      if (!this.dragging) return;
      const dx = e.clientX - this.startX;
      const dy = e.clientY - this.startY;
      const dist = Math.hypot(dx, dy);
      if (!this.pointerMoved && dist > 5) {
        this.pointerMoved = true;
        this.container.classList.add('is-dragging');
        this.onDragStart?.(this.baseNorm);
      }
      if (!this.pointerMoved) return;

      const now = performance.now();
      const dt = Math.max(0.004, (now - this.lastMoveTime) / 1000);
      this.lastMoveTime = now;

      let norm;
      if (this.currentIdiom === 'sheet') {
        norm = this.baseNorm + (-dy) / 140;
      } else {
        const travel = Math.max(120, Math.min(260, this.bayWidthA * 0.48));
        norm = this.baseNorm + dx / travel;
      }
      norm = clamp(norm, -0.2, 1.25);
      this.lastNorm = norm;
      this.onDragMove?.(norm, dt);
    });

    const finish = (e) => {
      if (!this.dragging) return;
      this.dragging = false;
      const segTarget = this.pendingSegTarget;
      this.pendingSegTarget = null;
      this.container.classList.remove('is-dragging');
      try {
        this.container.releasePointerCapture(e.pointerId);
      } catch {
        // ignore if already released
      }
      if (this.pointerMoved) {
        this.onDragEnd?.(this.lastNorm);
      } else if (e.type !== 'pointercancel') {
        if (segTarget !== null && Number.isFinite(segTarget) && this.onTarget) {
          this.onTarget(segTarget);
        } else {
          this.onTrigger?.();
        }
      }
    };

    this.container.addEventListener('pointerup', finish);
    this.container.addEventListener('pointercancel', finish);
  }

  _ensureIdiomDOM(idiom) {
    if (this.currentIdiom === idiom && this._refsA && this._refsB) return;
    this.currentIdiom = idiom;
    this.container.dataset.preview = idiom;
    this._refsA = buildBayDOM(idiom, 'A');
    this._refsB = buildBayDOM(idiom, 'B');
    this.bodyA.replaceChildren(this._refsA.root);
    this.bodyB.replaceChildren(this._refsB.root);
    this._measure();
  }

  render({ simulation, nameA, nameB, compareEnabled, idiom }) {
    if (idiom === 'pendulum') return;

    this._ensureIdiomDOM(idiom);

    if (this.lastCompare !== compareEnabled) {
      this.lastCompare = compareEnabled;
      this.bayB.hidden = !compareEnabled;
      this.grid.classList.toggle('single-bay', !compareEnabled);
      this._measure();
    }

    const dark = isDarkMode();
    if (this.lastDark !== dark) {
      this.lastDark = dark;
    }

    this.lastSpringX = simulation.springA.x;
    this.nameElA.textContent = truncateLabel(nameA, 22);
    this.nameElB.textContent = truncateLabel(nameB, 22);

    this._applyState(this._refsA, this.readoutElA, simulation.springA, this.bayWidthA, this.phoneWidthA, idiom, false, dark);
    if (compareEnabled) {
      this._applyState(this._refsB, this.readoutElB, simulation.springB, this.bayWidthB, this.phoneWidthB, idiom, true, dark);
    }
  }

  _applyState(refs, readoutEl, spring, bayW, phoneW, idiom, isB, dark) {
    const x = spring.x;
    const v = spring.v;
    const vSign = v >= 0 ? '+' : '';
    readoutEl.textContent = `x ${x.toFixed(2)} · v ${vSign}${v.toFixed(2)}`;

    if (idiom === 'card') {
      const cardW = (isB ? this.cardWidthB : this.cardWidthA) || 196;
      const sidePad = 16;
      const travel = Math.max(24, bayW - sidePad * 2 - cardW);
      const tx = (x - 0.5) * travel;
      const rot = clamp(v * 0.5, -5.5, 5.5);
      const sc = 1 + Math.min(0.03, Math.abs(v) * 0.0035);
      refs.card.style.transform = `translate3d(${tx.toFixed(2)}px, 0, 0) rotate(${rot.toFixed(2)}deg) scale(${sc.toFixed(4)})`;
      return;
    }

    if (idiom === 'switch') {
      const offRgb = dark ? [50, 53, 61] : [212, 212, 216];
      const onRgb = isB
        ? (dark ? [94, 155, 255] : [0, 102, 204])
        : (dark ? [48, 209, 88] : [40, 205, 65]);
      refs.track.style.backgroundColor = lerpRgb(offRgb, onRgb, x);
      const trackStretch = 1 + Math.max(0, x - 1, -x) * 0.1;
      refs.track.style.transform = `scaleX(${trackStretch.toFixed(4)})`;

      const dx = x > 1 ? 1 + (x - 1) * 0.42 : x < 0 ? x * 0.42 : x;
      const thumbStretch = 1 + Math.min(0.16, Math.abs(v) * 0.016);
      refs.thumb.style.transform = `translate3d(${(dx * 30).toFixed(2)}px, 0, 0) scaleX(${thumbStretch.toFixed(4)})`;
      refs.state.textContent = x >= 0.5 ? 'On' : 'Off';
      return;
    }

    if (idiom === 'sheet') {
      const cx = clamp(x, 0, 1);
      refs.bg.style.transform = `scale(${(1 - cx * 0.045).toFixed(4)})`;
      refs.scrim.style.opacity = (cx * 0.34).toFixed(3);
      refs.sheet.style.transform = `translate3d(0, ${((1 - x) * 102).toFixed(2)}px, 0)`;
      return;
    }

    if (idiom === 'drawer') {
      const cx = clamp(x, 0, 1);
      refs.scrim.style.opacity = (cx * 0.28).toFixed(3);
      refs.drawer.style.transform = `translate3d(${((x - 1) * 116).toFixed(2)}px, 0, 0)`;
      return;
    }

    if (idiom === 'island') {
      const maxW = Math.max(180, Math.min(248, phoneW - 22));
      const w = clamp(94 + x * 126, 76, maxW);
      const h = clamp(28 + x * 42, 24, 84);
      const r = 14 + clamp(x, 0, 1) * 10;
      refs.island.style.width = `${w.toFixed(1)}px`;
      refs.island.style.height = `${h.toFixed(1)}px`;
      refs.island.style.borderRadius = `${r.toFixed(1)}px`;
      refs.statusBar.style.opacity = clamp(1 - x * 2.1, 0, 1).toFixed(3);
      refs.compact.style.opacity = clamp(1 - x * 2.2, 0, 1).toFixed(3);
      refs.expanded.style.opacity = clamp((x - 0.35) * 1.8, 0, 1).toFixed(3);
      return;
    }

    if (idiom === 'popover') {
      const sc = clamp(0.82 + 0.18 * x, 0.68, 1.14);
      const ty = (1 - x) * -10;
      refs.menu.style.transform = `translate3d(0, ${ty.toFixed(2)}px, 0) scale(${sc.toFixed(4)})`;
      refs.menu.style.opacity = clamp(x * 1.45, 0, 1).toFixed(3);
      refs.trigger.classList.toggle('is-open', x > 0.3);
      return;
    }

    // 'pill' — Segmented Control
    const dx = x > 1 ? 1 + (x - 1) * 0.25 : x < 0 ? x * 0.25 : x;
    const stretch = 1 + Math.min(0.14, Math.abs(v) * 0.015);
    refs.thumb.style.transform = `translate3d(${(dx * 200).toFixed(2)}%, 0, 0) scaleX(${stretch.toFixed(4)})`;
    const idx = x < 0.33 ? 0 : x < 0.67 ? 1 : 2;
    refs.lblDay.classList.toggle('is-active', idx === 0);
    refs.lblWeek.classList.toggle('is-active', idx === 1);
    refs.lblMonth.classList.toggle('is-active', idx === 2);
    refs.caption.textContent = idx === 0 ? 'Showing Day' : idx === 1 ? 'Showing Week' : 'Showing Month';
  }
}
