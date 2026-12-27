import { clampParams, fromPhysical } from './spring.js';

const MAX_SNIPPET_BYTES = 16 * 1024;

function sanitizeName(raw) {
  const cleaned = String(raw || '')
    .replace(/[\r\n\u0000-\u001f\u007f<>]+/g, ' ')
    .replace(/\*\//g, '* /')
    .trim()
    .slice(0, 60);
  return cleaned || null;
}

function extractName(text) {
  const vernierMatch = text.match(/(?:\/\/|\/\*)\s*Vernier\s*[·:\-–]\s*([^\r\n*]+?)(?:\s*\([^)]*\))?\s*(?:\*\/|$)/im);
  if (vernierMatch) return sanitizeName(vernierMatch[1]);
  const specMatch = text.match(/^#\s*Motion\s*Spec\s*:\s*([^\r\n]+)/im);
  if (specMatch) return sanitizeName(specMatch[1]);
  return null;
}

function findNumber(text, keys) {
  for (const key of keys) {
    const re = new RegExp(`["']?\\b${key}\\b["']?\\s*[:=]\\s*(-?\\d+(?:\\.\\d+)?)`, 'i');
    const m = text.match(re);
    if (m) {
      const n = Number(m[1]);
      if (Number.isFinite(n)) return n;
    }
  }
  return null;
}

/**
 * Safely parse pasted SwiftUI, Core Animation, Framer Motion, React Spring, JSON,
 * or Vernier AI Motion Spec snippets into clamped Vernier spring parameters.
 * Zero eval; bounded to 16 KB.
 */
export function parseSpringSnippet(rawText) {
  if (typeof rawText !== 'string') return null;
  const text = rawText.trim();
  if (!text || text.length > MAX_SNIPPET_BYTES) return null;
  if (typeof TextEncoder !== 'undefined' && new TextEncoder().encode(text).byteLength > MAX_SNIPPET_BYTES) {
    return null;
  }

  const name = extractName(text);

  // 1. Try strict JSON first if it looks like a JSON object
  if (text.startsWith('{') && text.endsWith('}')) {
    try {
      const obj = JSON.parse(text);
      if (obj && typeof obj === 'object' && !Array.isArray(obj)) {
        const asNum = (v) => (typeof v === 'number' && Number.isFinite(v) ? v : null);
        const jsonDuration = asNum(obj.duration);
        const jsonBounce = asNum(obj.bounce);
        if (jsonDuration !== null && jsonBounce !== null) {
          const jsonMass = asNum(obj.mass);
          const jsonVel = asNum(obj.initialVelocity ?? obj.velocity);
          return {
            params: clampParams({
              duration: jsonDuration,
              bounce: jsonBounce,
              mass: jsonMass !== null ? jsonMass : 1.0,
              initialVelocity: jsonVel !== null ? jsonVel : 0.0,
            }),
            sourceLabel: 'JSON',
            name: sanitizeName(obj.name) || name,
          };
        }
        const k = asNum(obj.stiffness ?? obj.tension);
        const c = asNum(obj.damping ?? obj.friction);
        if (k !== null && c !== null && k > 0 && c > 0) {
          const jsonMass = asNum(obj.mass);
          const jsonVel = asNum(obj.initialVelocity ?? obj.velocity);
          return {
            params: fromPhysical({
              mass: jsonMass !== null ? jsonMass : 1.0,
              stiffness: k,
              damping: c,
              initialVelocity: jsonVel !== null ? jsonVel : 0.0,
            }),
            sourceLabel: 'JSON (SI)',
            name: sanitizeName(obj.name) || name,
          };
        }
      }
      return null;
    } catch {
      // fall through to flexible regex extraction for JS object literals
    }
  }

  // 2. SwiftUI perceptual: Spring(duration: X, bounce: Y)
  const duration = findNumber(text, ['duration']);
  const bounce = findNumber(text, ['bounce']);
  if (duration !== null && bounce !== null) {
    const mass = findNumber(text, ['mass']);
    const velocity = findNumber(text, ['initialVelocity', 'velocity']);
    return {
      params: clampParams({
        duration,
        bounce,
        mass: mass !== null ? mass : 1.0,
        initialVelocity: velocity !== null ? velocity : 0.0,
      }),
      sourceLabel: /^#\s*Motion\s*Spec/im.test(text) ? 'AI Spec' : 'SwiftUI Spring',
      name,
    };
  }

  // 3. SwiftUI legacy: .spring(response: X, dampingFraction: Y)
  const response = findNumber(text, ['response']);
  const dampingFraction = findNumber(text, ['dampingFraction']);
  if (response !== null && dampingFraction !== null) {
    const velocity = findNumber(text, ['initialVelocity', 'velocity']);
    return {
      params: clampParams({
        duration: response,
        bounce: 1.0 - dampingFraction,
        mass: 1.0,
        initialVelocity: velocity !== null ? velocity : 0.0,
      }),
      sourceLabel: 'SwiftUI response',
      name,
    };
  }

  // 4. Physical: SwiftUI / Framer / Motion / Core Animation / React Spring
  const stiffness = findNumber(text, ['stiffness', 'tension']);
  const damping = findNumber(text, ['damping', 'friction']);
  if (stiffness !== null && damping !== null && stiffness > 0 && damping > 0) {
    const mass = findNumber(text, ['mass']);
    const velocity = findNumber(text, ['initialVelocity', 'velocity']);
    let sourceLabel = 'Physical spring';
    if (/CASpringAnimation/i.test(text)) sourceLabel = 'Core Animation';
    else if (/\btension\b/i.test(text) || /\bfriction\b/i.test(text)) sourceLabel = 'React Spring';
    else if (/type\s*:\s*["']spring["']/i.test(text)) sourceLabel = 'Framer Motion';
    else if (/Spring\s*\(/i.test(text)) sourceLabel = 'SwiftUI Spring';
    return {
      params: fromPhysical({
        mass: mass !== null ? mass : 1.0,
        stiffness,
        damping,
        initialVelocity: velocity !== null ? velocity : 0.0,
      }),
      sourceLabel,
      name,
    };
  }

  return null;
}
