import { createHash, randomBytes, timingSafeEqual } from 'node:crypto';
import http from 'node:http';

const LOGIN_PATH = '/api/v1/auth/admin/login';
const SESSION_PATH = '/api/v1/auth/session';
const LOGOUT_PATH = '/api/v1/auth/logout';
const SESSION_TTL_MS = 12 * 60 * 60 * 1000;
const RATE_WINDOW_MS = 15 * 60 * 1000;
const MAX_ATTEMPTS = 5;
const MAX_BODY_BYTES = 4096;

function digest(value) {
  return createHash('sha256').update(value, 'utf8').digest();
}

function sendJson(response, status, payload, extraHeaders = {}) {
  response.writeHead(status, {
    'content-type': 'application/json; charset=utf-8',
    'cache-control': 'no-store',
    'x-content-type-options': 'nosniff',
    'referrer-policy': 'no-referrer',
    ...extraHeaders,
  });
  response.end(JSON.stringify(payload));
}

async function readJson(request) {
  let raw = '';
  for await (const chunk of request) {
    raw += chunk;
    if (Buffer.byteLength(raw) > MAX_BODY_BYTES) {
      const error = new Error('Request body too large');
      error.statusCode = 413;
      throw error;
    }
  }
  try {
    return JSON.parse(raw || '{}');
  } catch {
    const error = new Error('Invalid JSON');
    error.statusCode = 400;
    throw error;
  }
}

export function createAuthServer({
  adminKey = process.env.RONGYIN_ADMIN_KEY,
  allowedOrigin = process.env.RONGYIN_ALLOWED_ORIGIN,
  now = () => Date.now(),
} = {}) {
  if (typeof adminKey !== 'string' || adminKey.length < 32) {
    throw new Error('RONGYIN_ADMIN_KEY must be configured with at least 32 characters.');
  }

  const expectedDigest = digest(adminKey);
  const sessions = new Map();
  const attempts = new Map();

  const server = http.createServer(async (request, response) => {
    const origin = request.headers.origin;
    if (origin && (!allowedOrigin || origin !== allowedOrigin)) {
      return sendJson(response, 403, { error: 'origin_not_allowed' });
    }
    const corsHeaders = origin && allowedOrigin === origin
      ? { 'access-control-allow-origin': origin, 'vary': 'Origin' }
      : {};

    if (request.method === 'OPTIONS') {
      response.writeHead(204, {
        ...corsHeaders,
        'access-control-allow-methods': 'GET, POST, OPTIONS',
        'access-control-allow-headers': 'content-type, authorization',
        'access-control-max-age': '600',
      });
      return response.end();
    }

    const url = new URL(request.url ?? '/', 'http://localhost');
    if (request.method === 'GET' && url.pathname === '/healthz') {
      return sendJson(response, 200, { status: 'ok' }, corsHeaders);
    }

    if (request.method === 'POST' && url.pathname === LOGIN_PATH) {
      const ip = request.socket.remoteAddress ?? 'unknown';
      const currentTime = now();
      const record = attempts.get(ip);
      if (record && currentTime - record.startedAt < RATE_WINDOW_MS && record.count >= MAX_ATTEMPTS) {
        return sendJson(response, 429, { error: 'too_many_attempts' }, corsHeaders);
      }
      if (!record || currentTime - record.startedAt >= RATE_WINDOW_MS) {
        attempts.set(ip, { startedAt: currentTime, count: 0 });
      }

      let body;
      try {
        body = await readJson(request);
      } catch (error) {
        return sendJson(response, error.statusCode ?? 400, { error: 'invalid_request' }, corsHeaders);
      }
      const suppliedKey = typeof body.admin_key === 'string' ? body.admin_key : '';
      const suppliedDigest = digest(suppliedKey);
      const valid = timingSafeEqual(expectedDigest, suppliedDigest);
      if (!valid) {
        const current = attempts.get(ip);
        current.count += 1;
        return sendJson(response, 401, { error: 'invalid_credentials' }, corsHeaders);
      }

      attempts.delete(ip);
      const token = randomBytes(32).toString('base64url');
      sessions.set(digest(token).toString('hex'), { role: 'admin', expiresAt: currentTime + SESSION_TTL_MS });
      return sendJson(response, 200, {
        access_token: token,
        token_type: 'Bearer',
        expires_in: Math.floor(SESSION_TTL_MS / 1000),
        role: 'admin',
      }, corsHeaders);
    }

    if ((request.method === 'GET' && url.pathname === SESSION_PATH) ||
        (request.method === 'POST' && url.pathname === LOGOUT_PATH)) {
      const authorization = request.headers.authorization ?? '';
      const token = authorization.startsWith('Bearer ') ? authorization.slice(7) : '';
      const sessionKey = token ? digest(token).toString('hex') : '';
      const session = sessions.get(sessionKey);
      if (!session || session.expiresAt <= now()) {
        sessions.delete(sessionKey);
        return sendJson(response, 401, { error: 'unauthorized' }, corsHeaders);
      }
      if (request.method === 'POST') {
        sessions.delete(sessionKey);
        return sendJson(response, 200, { ok: true }, corsHeaders);
      }
      return sendJson(response, 200, { authenticated: true, role: 'admin' }, corsHeaders);
    }

    // There is deliberately no public registration endpoint.
    return sendJson(response, 404, { error: 'not_found' }, corsHeaders);
  });

  return server;
}

if (import.meta.url === new URL(process.argv[1] ?? '', 'file:').href) {
  const server = createAuthServer();
  const port = Number(process.env.PORT ?? 8080);
  server.listen(port, '0.0.0.0', () => {
    process.stdout.write(`RongYin admin auth API listening on port ${port}\n`);
  });
}
