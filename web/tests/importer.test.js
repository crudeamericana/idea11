import test from 'node:test';
import assert from 'node:assert/strict';
import { parseSpringSnippet } from '../public/js/core/importer.js';
import { derivePhysical } from '../public/js/core/spring.js';

test('parseSpringSnippet parses SwiftUI duration/bounce and legacy response/dampingFraction', () => {
  const sw = parseSpringSnippet('// Vernier · Modal Card\nlet spring = Spring(\n  duration: 0.45,\n  bounce: 0.25\n)');
  assert.ok(sw);
  assert.equal(sw.sourceLabel, 'SwiftUI Spring');
  assert.equal(sw.name, 'Modal Card');
  assert.equal(sw.params.duration, 0.45);
  assert.equal(sw.params.bounce, 0.25);

  const legacy = parseSpringSnippet('.spring(response: 0.55, dampingFraction: 0.72)');
  assert.ok(legacy);
  assert.equal(legacy.sourceLabel, 'SwiftUI response');
  assert.equal(legacy.params.duration, 0.55);
  assert.ok(Math.abs(legacy.params.bounce - 0.28) < 1e-6);
});

test('parseSpringSnippet parses Framer Motion, Core Animation, React Spring, JSON, and AI Spec', () => {
  const framer = parseSpringSnippet('const transition = { type: "spring", stiffness: 320, damping: 24, mass: 1.2, velocity: 1.5 };');
  assert.ok(framer);
  assert.equal(framer.sourceLabel, 'Framer Motion');
  const fp = derivePhysical(framer.params);
  assert.ok(Math.abs(fp.stiffness - 320) < 0.5);
  assert.ok(Math.abs(fp.damping - 24) < 0.2);
  assert.ok(Math.abs(fp.mass - 1.2) < 0.01);

  const ca = parseSpringSnippet('let anim = CASpringAnimation(keyPath: "position.x")\nanim.mass = 1.0\nanim.stiffness = 280\nanim.damping = 22');
  assert.ok(ca);
  assert.equal(ca.sourceLabel, 'Core Animation');

  const rs = parseSpringSnippet('config: { tension: 260, friction: 20 }');
  assert.ok(rs);
  assert.equal(rs.sourceLabel, 'React Spring');

  const json = parseSpringSnippet('{"name":"Snap */ evil","duration":0.32,"bounce":0.18}');
  assert.ok(json);
  assert.equal(json.sourceLabel, 'JSON');
  assert.equal(json.name.includes('*/'), false);
  assert.equal(json.params.duration, 0.32);

  const spec = parseSpringSnippet('# Motion Spec: Island Pop\nElement: Dynamic Island\nSwiftUI: Spring(duration: 0.56, bounce: 0.34)');
  assert.ok(spec);
  assert.equal(spec.sourceLabel, 'AI Spec');
  assert.equal(spec.name, 'Island Pop');
  assert.equal(spec.params.duration, 0.56);
});

test('parseSpringSnippet safely rejects garbage, empty, coerced JSON, and oversized strings', () => {
  assert.equal(parseSpringSnippet(''), null);
  assert.equal(parseSpringSnippet('hello world'), null);
  assert.equal(parseSpringSnippet('a'.repeat(20000)), null);
  assert.equal(parseSpringSnippet('{"name":"' + 'é'.repeat(9000) + '","duration":0.4,"bounce":0.1}'), null);
  assert.equal(parseSpringSnippet('{"stiffness": -50, "damping": 10}'), null);
  assert.equal(parseSpringSnippet('{"duration": null, "bounce": false}'), null);
  assert.equal(parseSpringSnippet('{"duration": "", "bounce": []}'), null);
  assert.equal(parseSpringSnippet('{"stiffness": true, "damping": 20}'), null);
  assert.equal(parseSpringSnippet('{"duration": 0.4, "bounce": "0.2"}'), null);
});
