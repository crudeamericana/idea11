import http from 'node:http';
import fs from 'node:fs';
import path from 'node:path';
import zlib from 'node:zlib';
import crypto from 'node:crypto';
import { fileURLToPath, pathToFileURL } from 'node:url';

const __filename = fileURLToPath(import.meta.url);
const __dirname = path.dirname(__filename);
const PUBLIC_DIR = path.resolve(__dirname, 'public');

const MIME_TYPES = {
  '.html': 'text/html; charset=utf-8',
  '.css': 'text/css; charset=utf-8',
  '.js': 'text/javascript; charset=utf-8',
  '.mjs': 'text/javascript; charset=utf-8',
  '.json': 'application/json; charset=utf-8',
  '.svg': 'image/svg+xml',
  '.png': 'image/png',
  '.jpg': 'image/jpeg',
  '.jpeg': 'image/jpeg',
  '.webp': 'image/webp',
  '.ico': 'image/x-icon',
  '.woff2': 'font/woff2',
  '.txt': 'text/plain; charset=utf-8',
};

const COMPRESSIBLE = new Set([
  '.html',
  '.css',
  '.js',
  '.mjs',
  '.json',
  '.svg',
  '.txt',
]);

const SECURITY_HEADERS = {
  'X-Content-Type-Options': 'nosniff',
  'Referrer-Policy': 'strict-origin-when-cross-origin',
  'X-Frame-Options': 'SAMEORIGIN',
  'Cross-Origin-Opener-Policy': 'same-origin',
  'Strict-Transport-Security': 'max-age=31536000; includeSubDomains',
  'Permissions-Policy': 'camera=(), microphone=(), geolocation=()',
  'Content-Security-Policy':
    "default-src 'self'; script-src 'self'; style-src 'self'; img-src 'self' data: blob:; media-src 'self' blob:; font-src 'self'; connect-src 'self'; object-src 'none'; base-uri 'self'; frame-ancestors 'self'",
};

// In-memory cache keyed by absolute file path, invalidated when mtimeMs/size changes
const assetCache = new Map();

function loadCachedAsset(filePath, ext) {
  const stat = fs.statSync(filePath);
  const existing = assetCache.get(filePath);
  if (existing && existing.mtimeMs === stat.mtimeMs && existing.size === stat.size) {
    return existing;
  }
  const raw = fs.readFileSync(filePath);
  const etag = `"${crypto.createHash('sha1').update(raw).digest('hex').slice(0, 16)}"`;
  const canCompress = COMPRESSIBLE.has(ext) && raw.length >= 256;
  const br = canCompress
    ? zlib.brotliCompressSync(raw, { params: { [zlib.constants.BROTLI_PARAM_QUALITY]: 5 } })
    : null;
  const gzip = canCompress ? zlib.gzipSync(raw, { level: 6 }) : null;
  const entry = { mtimeMs: stat.mtimeMs, size: stat.size, raw, br, gzip, etag };
  assetCache.set(filePath, entry);
  return entry;
}

function sendAsset(req, res, statusCode, entry, ext, cacheControl) {
  const headers = {
    ...SECURITY_HEADERS,
    'Content-Type': MIME_TYPES[ext] || 'application/octet-stream',
    'Cache-Control': cacheControl,
    ETag: entry.etag,
    Vary: 'Accept-Encoding',
  };

  if (req.headers['if-none-match'] === entry.etag && statusCode === 200) {
    res.writeHead(304, headers);
    res.end();
    return;
  }

  const acceptEncoding = String(req.headers['accept-encoding'] || '');
  if (entry.br && /\bbr\b/.test(acceptEncoding)) {
    headers['Content-Encoding'] = 'br';
    headers['Content-Length'] = entry.br.length;
    res.writeHead(statusCode, headers);
    res.end(req.method === 'HEAD' ? undefined : entry.br);
    return;
  }

  if (entry.gzip && /\bgzip\b/.test(acceptEncoding)) {
    headers['Content-Encoding'] = 'gzip';
    headers['Content-Length'] = entry.gzip.length;
    res.writeHead(statusCode, headers);
    res.end(req.method === 'HEAD' ? undefined : entry.gzip);
    return;
  }

  headers['Content-Length'] = entry.raw.length;
  res.writeHead(statusCode, headers);
  res.end(req.method === 'HEAD' ? undefined : entry.raw);
}

function sendJSON(req, res, statusCode, payload) {
  const raw = Buffer.from(JSON.stringify(payload), 'utf8');
  const etag = `"${crypto.createHash('sha1').update(raw).digest('hex').slice(0, 16)}"`;
  sendAsset(req, res, statusCode, { raw, br: null, gzip: null, etag }, '.json', 'no-store');
}

function resolveSafeStaticPath(requestPath) {
  let decoded;
  try {
    decoded = decodeURIComponent(requestPath);
  } catch {
    return { status: 400, filePath: null };
  }

  if (decoded.includes('\0')) {
    return { status: 400, filePath: null };
  }

  const rawSegments = requestPath.split(/[\\/]+/);
  if (rawSegments.some((seg) => seg === '..' || seg.toLowerCase() === '%2e%2e')) {
    return { status: 403, filePath: null };
  }

  const normalized = path.posix.normalize(decoded).replace(/^\/+/, '');
  if (normalized.startsWith('..') || path.isAbsolute(normalized)) {
    return { status: 403, filePath: null };
  }

  const candidate = path.resolve(PUBLIC_DIR, normalized || 'index.html');
  const relative = path.relative(PUBLIC_DIR, candidate);
  if (relative.startsWith('..') || path.isAbsolute(relative)) {
    return { status: 403, filePath: null };
  }

  return { status: 200, filePath: candidate };
}

export function createServer() {
  return http.createServer((req, res) => {
    const method = req.method || 'GET';
    if (method !== 'GET' && method !== 'HEAD') {
      sendJSON(req, res, 405, { error: 'Method not allowed' });
      return;
    }

    const rawUrl = String(req.url || '/');
    const qIdx = rawUrl.indexOf('?');
    const rawPathname = qIdx >= 0 ? rawUrl.slice(0, qIdx) : rawUrl;

    if (rawPathname === '/healthz' || rawPathname === '/health' || rawPathname === '/api/health') {
      sendJSON(req, res, 200, { ok: true, app: 'vernier' });
      return;
    }

    if (/%2e%2e|\.\./i.test(rawPathname)) {
      sendJSON(req, res, 403, { error: 'Forbidden' });
      return;
    }

    const resolved = resolveSafeStaticPath(rawPathname);
    if (resolved.status !== 200 || !resolved.filePath) {
      sendJSON(req, res, resolved.status, {
        error: resolved.status === 400 ? 'Bad request' : 'Forbidden',
      });
      return;
    }

    let targetPath = resolved.filePath;
    let stat = null;
    try {
      stat = fs.statSync(targetPath);
    } catch {
      stat = null;
    }

    if (stat && stat.isDirectory()) {
      targetPath = path.join(targetPath, 'index.html');
      try {
        stat = fs.statSync(targetPath);
      } catch {
        stat = null;
      }
    }

    if (!stat || !stat.isFile()) {
      const ext = path.extname(rawPathname);
      if (!ext) {
        const indexPath = path.join(PUBLIC_DIR, 'index.html');
        try {
          const entry = loadCachedAsset(indexPath, '.html');
          sendAsset(req, res, 200, entry, '.html', 'no-cache');
          return;
        } catch {
          sendJSON(req, res, 500, { error: 'Missing index.html' });
          return;
        }
      }
      sendJSON(req, res, 404, { error: 'Not found' });
      return;
    }

    const ext = path.extname(targetPath).toLowerCase();
    // Always revalidate HTML/JS/CSS with ETag so deploys never mix stale assets
    const cacheControl =
      ext === '.html'
        ? 'no-cache'
        : ext === '.js' || ext === '.css' || ext === '.mjs'
          ? 'public, max-age=0, must-revalidate'
          : 'public, max-age=3600';

    try {
      const entry = loadCachedAsset(targetPath, ext);
      sendAsset(req, res, 200, entry, ext, cacheControl);
    } catch {
      sendJSON(req, res, 500, { error: 'Failed to read asset' });
    }
  });
}

const isDirectRun =
  process.argv[1] && import.meta.url === pathToFileURL(path.resolve(process.argv[1])).href;

if (isDirectRun) {
  const port = Number(process.env.PORT) || 8080;
  const host = process.env.K_SERVICE ? '0.0.0.0' : '127.0.0.1';
  const server = createServer();
  server.listen(port, host, () => {
    console.log(`Vernier server listening at http://localhost:${port}`);
  });
}
