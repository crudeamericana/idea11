import test from 'node:test';
import assert from 'node:assert/strict';
import { DEFAULT_SPRING_A } from '../public/js/core/spring.js';
import { EXPORT_FORMATS, exportCode } from '../public/js/core/exporter.js';
import { tokenizeCode } from '../public/js/core/highlighter.js';
import { LibraryStore } from '../public/js/core/library.js';
import { encodeCurveToQuery, decodeCurveFromQuery, VALID_IDIOMS } from '../public/js/core/url-state.js';
import { MOTION_PRESETS } from '../public/js/core/presets.js';

function createMemoryStorage() {
  const map = new Map();
  return {
    getItem: (k) => (map.has(k) ? map.get(k) : null),
    setItem: (k, v) => map.set(k, String(v)),
    removeItem: (k) => map.delete(k),
  };
}

test('all 5 export formats are strictly branded Vernier with zero Escapement leakage', () => {
  for (const fmt of EXPORT_FORMATS) {
    const out = exportCode(fmt.id, 'Detent Snap', DEFAULT_SPRING_A);
    assert.ok(out.length > 40, `Empty output for ${fmt.id}`);
    assert.equal(/escapement/i.test(out), false, `Found old brand in ${fmt.id}: ${out}`);
    if (fmt.id !== 'aiSpec') {
      assert.ok(out.includes('Vernier'), `Missing Vernier brand in ${fmt.id}`);
    }
  }
  const appKit = exportCode('appKit', 'Test', DEFAULT_SPRING_A);
  assert.ok(appKit.includes('vernier.move'));
  const css = exportCode('cssLinear', 'Test', DEFAULT_SPRING_A);
  assert.ok(css.includes('--ease: linear('));
  assert.ok(css.includes('var(--ease)'));
  const aiSpec = exportCode('aiSpec', 'Island Pop', DEFAULT_SPRING_A, { idiom: 'island' });
  assert.ok(aiSpec.includes('Element: Dynamic Island'));
  assert.ok(aiSpec.includes('Framer:'));
  assert.ok(aiSpec.includes('CSS linear():'));
});

test('highlighter preserves raw text verbatim, handles multiline block comments, and stays XSS-safe', () => {
  const malicious = '// Vernier · <img src=x onerror=alert(1)>\nlet spring = Spring(duration: 0.42, bounce: 0.28)';
  const lines = tokenizeCode(malicious, 'swiftUI');
  const reconstructed = lines.map((tokens) => tokens.map((t) => t.text).join('')).join('\n');
  assert.equal(reconstructed, malicious);
  assert.ok(lines[0].some((t) => t.type === 'comment'));
  assert.ok(lines[1].some((t) => t.type === 'keyword' && t.text === 'let'));
  assert.ok(lines[1].some((t) => t.type === 'type' && t.text === 'Spring'));

  const css = '/* Vernier · Detent Snap\n   max error 0.70% */\n.motion { transition: transform 400ms linear(0, 1); }';
  const cssLines = tokenizeCode(css, 'cssLinear');
  assert.deepEqual(cssLines[0].map((t) => t.type), ['comment']);
  assert.deepEqual(cssLines[1].map((t) => t.type), ['comment']);
  assert.ok(cssLines[2].some((t) => t.type === 'prop'));
});

test('exporter neutralizes comment-injection sequences in names', () => {
  const evilName = 'Foo\nbar */ .hack { color: red } /*';
  const cssOut = exportCode('cssLinear', evilName, DEFAULT_SPRING_A);
  assert.equal(cssOut.includes('\nbar'), false);
  const firstClose = cssOut.indexOf('*/');
  assert.ok(firstClose > cssOut.indexOf('max error'), 'Name broke out of CSS block comment');
});

test('URL state round-trips all 8 idioms and sanitizes malicious/NaN/empty inputs', () => {
  for (const idiom of VALID_IDIOMS) {
    const q = encodeCurveToQuery({
      params: { duration: 0.56, bounce: 0.34, mass: 1.5, initialVelocity: 2.5 },
      idiom,
      abEnabled: true,
      name: 'Hero <script> Pop',
    });
    const parsed = decodeCurveFromQuery(q);
    assert.equal(parsed.params.duration, 0.56);
    assert.equal(parsed.params.bounce, 0.34);
    assert.equal(parsed.params.mass, 1.5);
    assert.equal(parsed.params.initialVelocity, 2.5);
    assert.equal(parsed.idiom, idiom === 'card' ? null : idiom);
    assert.equal(parsed.abEnabled, true);
    assert.equal(parsed.name.includes('<'), false);
  }

  for (const preset of MOTION_PRESETS) {
    assert.ok(
      preset.defaultIdiom === null || VALID_IDIOMS.includes(preset.defaultIdiom),
      `Invalid defaultIdiom on preset ${preset.name}: ${preset.defaultIdiom}`
    );
  }

  const hostile = decodeCurveFromQuery('?d=NaN&b=999&m=-5&v=&idiom=__proto__&ab=0&name=x%0Aalert(1)*/y');
  assert.equal(hostile.params.duration, 0.42);
  assert.equal(hostile.params.bounce, 0.85);
  assert.equal(hostile.params.mass, 0.2);
  assert.equal(hostile.params.initialVelocity, 0.0);
  assert.equal(hostile.idiom, null);
  assert.equal(hostile.abEnabled, false);
  assert.equal(hostile.name.includes('\n'), false);
  assert.equal(hostile.name.includes('*/'), false);
});

test('LibraryStore handles 500-curve stress test, duplicate ID import, delete/restore, and corrupt recovery', () => {
  const mem = createMemoryStorage();
  const store = new LibraryStore(mem);

  const batch = Array.from({ length: 500 }, (_, i) => ({
    id: `stress-${i}`,
    name: `Curve ${i}`,
    params: { duration: 0.2 + (i % 10) * 0.08, bounce: (i % 5) * 0.1 },
    notes: `Note ${i}`,
    sourceType: i % 3 === 0 ? 'extractedVideo' : 'custom',
  }));
  const added = store.importJSON(JSON.stringify(batch));
  assert.equal(added, 500);
  assert.equal(store.savedCurves.length, 500);

  // Re-importing same IDs re-keys cleanly
  const dupAdded = store.importJSON(JSON.stringify([batch[0]]));
  assert.equal(dupAdded, 1);
  assert.equal(store.savedCurves.length, 501);
  const idSet = new Set(store.savedCurves.map((c) => c.id));
  assert.equal(idSet.size, 501);

  // Delete + restore round-trip
  const target = store.savedCurves[0];
  const removed = store.delete(target.id);
  assert.equal(store.savedCurves.length, 500);
  store.restore(removed);
  assert.equal(store.savedCurves.length, 501);

  // Corrupt JSON recovery
  mem.setItem('vernier.library.v1', '{not valid json!!!');
  const recovered = new LibraryStore(mem);
  assert.equal(recovered.recoveredFromCorrupt, true);
  assert.equal(recovered.savedCurves.length, 0);
});
