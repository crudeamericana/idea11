export function getCanvasPalette() {
  const cs = getComputedStyle(document.documentElement);
  const meta = document.querySelector('meta[name="color-scheme"]');
  const scheme = meta?.content || 'light dark';
  const osDark =
    typeof window !== 'undefined' &&
    window.matchMedia &&
    window.matchMedia('(prefers-color-scheme: dark)').matches;
  const isDark = scheme === 'dark' || (scheme === 'light dark' && osDark);

  const read = (name, fallback) => {
    const val = cs.getPropertyValue(name).trim();
    return val || fallback;
  };

  // Resolve exact hex strings per active mode for 100% reliable Canvas 2D stroke/fill across browsers
  void read;
  if (isDark) {
    return {
      isDark: true,
      bg: '#0D0E10',
      surface: '#1A1C20',
      subtle: '#222429',
      grid: 'rgba(255, 255, 255, 0.065)',
      gridStrong: 'rgba(255, 255, 255, 0.14)',
      axis: 'rgba(255, 255, 255, 0.22)',
      text: '#F2F2F4',
      textSecondary: '#A6A6AF',
      textMuted: '#8E8E98',
      curveA: '#F2F2F4',
      curveAFill: 'rgba(242, 242, 244, 0.045)',
      curveB: '#4C8DFF',
      trail: '#F59E0B',
      pillBg: '#262930',
      pillText: '#F2F2F4',
      pillBorder: 'rgba(255, 255, 255, 0.16)',
      specimenAFg: '#0D0E10',
      specimenABg: '#F2F2F4',
      specimenBBg: 'rgba(76, 141, 255, 0.12)',
      specimenBBorder: '#4C8DFF',
      specimenBText: '#9CC2FF',
      crosshairRing: 'rgba(13, 14, 16, 0.72)',
      crosshairStroke: '#FFFFFF',
    };
  }
  return {
    isDark: false,
    bg: '#FFFFFF',
    surface: '#FFFFFF',
    subtle: '#F2F2F4',
    grid: 'rgba(0, 0, 0, 0.055)',
    gridStrong: 'rgba(0, 0, 0, 0.12)',
    axis: 'rgba(0, 0, 0, 0.20)',
    text: '#18181B',
    textSecondary: '#4E4E56',
    textMuted: '#63636D',
    curveA: '#18181B',
    curveAFill: 'rgba(24, 24, 27, 0.035)',
    curveB: '#0066CC',
    trail: '#B45309',
    pillBg: '#18181B',
    pillText: '#FFFFFF',
    pillBorder: '#18181B',
    specimenAFg: '#FFFFFF',
    specimenABg: '#18181B',
    specimenBBg: '#FFFFFF',
    specimenBBorder: '#0066CC',
    specimenBText: '#0055AA',
    crosshairRing: 'rgba(0, 0, 0, 0.65)',
    crosshairStroke: '#FFFFFF',
  };
}

export function resizeHiDPICanvas(canvas) {
  const rect = canvas.getBoundingClientRect();
  const dpr = Math.max(1, Math.min(3, window.devicePixelRatio || 1));
  const width = Math.max(1, Math.round(rect.width));
  const height = Math.max(1, Math.round(rect.height));
  const targetW = Math.round(width * dpr);
  const targetH = Math.round(height * dpr);
  if (canvas.width !== targetW || canvas.height !== targetH) {
    canvas.width = targetW;
    canvas.height = targetH;
  }
  const ctx = canvas.getContext('2d');
  ctx.setTransform(dpr, 0, 0, dpr, 0, 0);
  return { ctx, width, height };
}

export function drawRoundedRect(ctx, x, y, w, h, r) {
  const rad = Math.min(r, w / 2, h / 2);
  ctx.beginPath();
  ctx.moveTo(x + rad, y);
  ctx.arcTo(x + w, y, x + w, y + h, rad);
  ctx.arcTo(x + w, y + h, x, y + h, rad);
  ctx.arcTo(x, y + h, x, y, rad);
  ctx.arcTo(x, y, x + w, y, rad);
  ctx.closePath();
}

export function truncateLabel(str, maxLen = 14) {
  const s = String(str || '').trim();
  if (s.length <= maxLen) return s;
  return `${s.slice(0, maxLen - 1)}…`;
}

export function createSparklineSVG(samples, strokeColor = 'currentColor') {
  const NS = 'http://www.w3.org/2000/svg';
  const svg = document.createElementNS(NS, 'svg');
  svg.setAttribute('viewBox', '0 0 42 20');
  svg.setAttribute('class', 'sparkline-svg');
  svg.setAttribute('aria-hidden', 'true');

  // Target hairline at y=1 -> 4px from top
  const targetLine = document.createElementNS(NS, 'line');
  targetLine.setAttribute('x1', '0');
  targetLine.setAttribute('y1', '6');
  targetLine.setAttribute('x2', '42');
  targetLine.setAttribute('y2', '6');
  targetLine.setAttribute('stroke', 'currentColor');
  targetLine.setAttribute('stroke-opacity', '0.16');
  targetLine.setAttribute('stroke-dasharray', '2 2');
  svg.appendChild(targetLine);

  const pts = samples.map((s) => {
    const px = (s.u * 40 + 1).toFixed(1);
    const clampedY = Math.max(-0.25, Math.min(1.45, s.y));
    const py = (18 - clampedY * 12).toFixed(1);
    return `${px},${py}`;
  });
  const poly = document.createElementNS(NS, 'polyline');
  poly.setAttribute('fill', 'none');
  poly.setAttribute('stroke', strokeColor);
  poly.setAttribute('stroke-width', '1.6');
  poly.setAttribute('stroke-linecap', 'round');
  poly.setAttribute('stroke-linejoin', 'round');
  poly.setAttribute('points', pts.join(' '));
  svg.appendChild(poly);
  return svg;
}
