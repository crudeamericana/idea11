import { derivePhysical } from './spring.js';
import { analyzeSpring, sampleCSSLinearStops } from './solver.js';

export const EXPORT_FORMATS = Object.freeze([
  { id: 'swiftUI', label: 'SwiftUI' },
  { id: 'appKit', label: 'AppKit' },
  { id: 'cssLinear', label: 'CSS' },
  { id: 'framer', label: 'Framer' },
  { id: 'aiSpec', label: 'AI Spec' },
]);

function fmt(value, digits) {
  return Number(value).toFixed(digits);
}

const IDIOM_LABELS = Object.freeze({
  card: 'Task Card',
  switch: 'Toggle Switch',
  sheet: 'Modal Sheet',
  drawer: 'Sidebar Drawer',
  island: 'Dynamic Island',
  popover: 'Toolbar Popover',
  pill: 'Segmented Pill',
  pendulum: 'Pendulum',
});

export function exportCode(format, name, params, options = {}) {
  const safeName =
    String(name || 'Custom Spring')
      .replace(/[\r\n\u0000-\u001f\u007f]+/g, ' ')
      .replace(/\*\//g, '* /')
      .trim() || 'Custom Spring';
  const idiomLabel = IDIOM_LABELS[options?.idiom] || 'UI element';
  const p = derivePhysical(params);
  const m = analyzeSpring(p);

  const dur = fmt(p.duration, 2);
  const bnc = fmt(p.bounce, 2);
  const mass = fmt(p.mass, 2);
  const k = fmt(p.stiffness, 1);
  const c = fmt(p.damping, 1);
  const vel = fmt(p.initialVelocity, 2);
  const settleMS = Math.round(m.settlingTime * 1000);
  const overshoot = fmt(m.peakOvershootPercent, 2);
  const zeta = fmt(m.dampingRatio, 3);
  const omega = fmt(p.omega, 2);

  switch (format) {
    case 'swiftUI':
      if (Math.abs(p.mass - 1.0) < 0.01 && Math.abs(p.initialVelocity) < 0.01) {
        return [
          `// Vernier · ${safeName}`,
          'let spring = Spring(',
          `  duration: ${dur},`,
          `  bounce: ${bnc}`,
          ')',
          '',
          'withAnimation(.spring(spring)) {',
          '  offset = target',
          '}',
          `// k=${k}  c=${c}  ζ=${zeta}`,
        ].join('\n');
      }
      return [
        `// Vernier · ${safeName}`,
        'let spring = Spring(',
        `  mass: ${mass},`,
        `  stiffness: ${k},`,
        `  damping: ${c}`,
        ')',
        '',
        'withAnimation(.spring(spring)) {',
        '  offset = target',
        '}',
        `// dur=${dur}s  bnc=${bnc}  v0=${vel}`,
      ].join('\n');

    case 'appKit':
      return [
        `// Vernier · ${safeName} (Core Animation)`,
        'let anim = CASpringAnimation(keyPath: "position.x")',
        `anim.mass = ${mass}`,
        `anim.stiffness = ${k}`,
        `anim.damping = ${c}`,
        `anim.initialVelocity = ${vel}`,
        `anim.duration = anim.settlingDuration // ~${settleMS}ms`,
        'layer.add(anim, forKey: "vernier.move")',
      ].join('\n');

    case 'cssLinear': {
      const sampled = sampleCSSLinearStops(p, 0.008, 22);
      const stopLines = sampled.stops.map((stop, idx) => {
        const val = fmt(stop.value, 3);
        const pct = fmt(stop.percent, 1);
        const comma = idx < sampled.stops.length - 1 ? ',' : '';
        if (idx === 0 || idx === sampled.stops.length - 1) {
          return `  ${val}${comma}`;
        }
        return `  ${val} ${pct}%${comma}`;
      });
      const ms = Math.round(sampled.duration * 1000);
      const errPct = fmt(sampled.actualMaxError * 100, 2);
      return [
        `/* Vernier · ${safeName}`,
        `   max error ${errPct}% */`,
        '.motion {',
        '  --ease: linear(',
        ...stopLines,
        '  );',
        `  transition: transform ${ms}ms var(--ease);`,
        '}',
      ].join('\n');
    }

    case 'framer':
      return [
        `// Vernier · ${safeName}`,
        'const transition = {',
        '  type: "spring",',
        `  stiffness: ${k},`,
        `  damping: ${c},`,
        `  mass: ${mass},`,
        `  velocity: ${vel},`,
        '};',
        `// ζ=${zeta} · ${settleMS}ms · +${overshoot}%`,
      ].join('\n');

    case 'aiSpec':
      return [
        `# Motion Spec: ${safeName}`,
        `Element: ${idiomLabel}`,
        `SwiftUI: Spring(duration: ${dur}, bounce: ${bnc})`,
        `Framer: { type: "spring", stiffness: ${k}, damping: ${c}, mass: ${mass}, velocity: ${vel} }`,
        `CSS linear(): ${settleMS}ms settling · max overshoot +${overshoot}%`,
        `Physics: ${p.regime} · ζ=${zeta} · ω₀=${omega} rad/s`,
        'Interrupt: preserve live (x, v) velocity mid-flight',
        'Reduce Motion: 120ms ease-out opacity fade',
      ].join('\n');

    default:
      return exportCode('swiftUI', safeName, p, options);
  }
}
