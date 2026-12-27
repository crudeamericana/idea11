import { clampParams } from './spring.js';

export const VALID_IDIOMS = Object.freeze(['card', 'switch', 'sheet', 'drawer', 'island', 'popover', 'pill', 'pendulum']);

export function encodeCurveToQuery({
  params,
  idiom = 'card',
  abEnabled = true,
  name = '',
}) {
  const p = clampParams(params);
  const sp = new URLSearchParams();
  sp.set('d', p.duration.toFixed(2));
  sp.set('b', p.bounce.toFixed(2));
  if (Math.abs(p.mass - 1.0) >= 0.01) sp.set('m', p.mass.toFixed(2));
  if (Math.abs(p.initialVelocity) >= 0.01) sp.set('v', p.initialVelocity.toFixed(2));
  if (VALID_IDIOMS.includes(idiom) && idiom !== 'card') sp.set('idiom', idiom);
  if (!abEnabled) sp.set('ab', '0');
  else sp.set('ab', '1');
  const cleanName = String(name || '')
    .replace(/[\r\n\u0000-\u001f\u007f<>]+/g, ' ')
    .replace(/\*\//g, '* /')
    .trim()
    .slice(0, 60);
  if (cleanName) sp.set('name', cleanName);
  return `?${sp.toString()}`;
}

export function decodeCurveFromQuery(search) {
  if (!search || typeof search !== 'string') return null;
  const sp = new URLSearchParams(search.startsWith('?') ? search : `?${search}`);
  const hasAny = sp.has('d') || sp.has('b') || sp.has('m') || sp.has('v') || sp.has('idiom') || sp.has('ab') || sp.has('name');
  if (!hasAny) return null;

  const parseNum = (key, fallback) => {
    if (!sp.has(key)) return fallback;
    const raw = sp.get(key);
    if (raw === null || raw.trim() === '') return fallback;
    const val = Number(raw);
    return Number.isFinite(val) ? val : fallback;
  };

  const hasParams = sp.has('d') || sp.has('b') || sp.has('m') || sp.has('v');
  const params = hasParams
    ? clampParams({
        duration: parseNum('d', 0.42),
        bounce: parseNum('b', 0.28),
        mass: parseNum('m', 1.0),
        initialVelocity: parseNum('v', 0.0),
      })
    : null;

  const rawIdiom = sp.get('idiom');
  const idiom = VALID_IDIOMS.includes(rawIdiom) ? rawIdiom : null;

  let abEnabled = null;
  if (sp.has('ab')) {
    abEnabled = sp.get('ab') === '1' || sp.get('ab') === 'true';
  }

  const rawName = sp.get('name');
  const name = rawName
    ? String(rawName)
        .replace(/[\r\n\u0000-\u001f\u007f<>]+/g, ' ')
        .replace(/\*\//g, '* /')
        .trim()
        .slice(0, 60)
    : null;

  return { params, idiom, abEnabled, name };
}
