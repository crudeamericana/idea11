import test from 'node:test';
import assert from 'node:assert/strict';
import http from 'node:http';
import { createServer } from '../server.js';

function request(port, reqPath, { method = 'GET', headers = {} } = {}) {
  return new Promise((resolve, reject) => {
    const req = http.request(
      { host: '127.0.0.1', port, path: reqPath, method, headers },
      (res) => {
        const chunks = [];
        res.on('data', (c) => chunks.push(c));
        res.on('end', () => {
          resolve({
            status: res.statusCode,
            headers: res.headers,
            body: Buffer.concat(chunks),
          });
        });
      }
    );
    req.on('error', reject);
    req.end();
  });
}

test('server serves healthz, static assets with security headers, gzip, SPA fallback, and blocks traversal', async () => {
  const server = createServer();
  await new Promise((r) => server.listen(0, '127.0.0.1', r));
  const { port } = server.address();

  try {
    const health = await request(port, '/healthz');
    assert.equal(health.status, 200);
    assert.deepEqual(JSON.parse(health.body.toString('utf8')), { ok: true, app: 'vernier' });

    const apiHealth = await request(port, '/api/health');
    assert.equal(apiHealth.status, 200);
    assert.deepEqual(JSON.parse(apiHealth.body.toString('utf8')), { ok: true, app: 'vernier' });

    const home = await request(port, '/');
    assert.equal(home.status, 200);
    assert.match(home.headers['content-type'], /text\/html/);
    assert.equal(home.headers['x-content-type-options'], 'nosniff');
    assert.equal(home.headers['x-frame-options'], 'SAMEORIGIN');
    assert.ok(home.headers['strict-transport-security']);
    assert.ok(home.headers['content-security-policy']);
    assert.equal(home.headers['content-security-policy'].includes('unsafe-inline'), false);
    assert.ok(home.headers['etag']);
    assert.match(home.body.toString('utf8'), /<title>Vernier/);

    // 304 ETag check
    const notMod = await request(port, '/', {
      headers: { 'if-none-match': home.headers['etag'] },
    });
    assert.equal(notMod.status, 304);

    // Gzip check
    const gz = await request(port, '/styles.css', {
      headers: { 'accept-encoding': 'gzip' },
    });
    assert.equal(gz.status, 200);
    assert.equal(gz.headers['content-encoding'], 'gzip');
    assert.match(gz.headers['content-type'], /text\/css/);

    // JS MIME & must-revalidate
    const js = await request(port, '/js/app.js');
    assert.equal(js.status, 200);
    assert.match(js.headers['content-type'], /javascript/);
    assert.match(js.headers['cache-control'], /must-revalidate/);

    // SPA fallback
    const spa = await request(port, '/bench/detent');
    assert.equal(spa.status, 200);
    assert.match(spa.body.toString('utf8'), /<title>Vernier/);

    // Missing asset with extension returns 404
    const miss = await request(port, '/does-not-exist.js');
    assert.equal(miss.status, 404);

    // Traversal rejections
    const trav1 = await request(port, '/../package.json');
    assert.equal(trav1.status, 403);
    const trav2 = await request(port, '/%2e%2e/server.js');
    assert.equal(trav2.status, 403);

    // Disallowed method
    const post = await request(port, '/healthz', { method: 'POST' });
    assert.equal(post.status, 405);
  } finally {
    await new Promise((r) => server.close(r));
  }
});
