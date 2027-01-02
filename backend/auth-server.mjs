import { createHash, randomBytes, timingSafeEqual } from 'node:crypto';
import http from 'node:http';
import { mkdir, readFile, rename, writeFile } from 'node:fs/promises';
import { dirname, resolve } from 'node:path';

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
  dataFile = process.env.RONGYIN_DATA_FILE ?? './data/rongyin.json',
} = {}) {
  if (typeof adminKey !== 'string' || adminKey.length < 32) {
    throw new Error('RONGYIN_ADMIN_KEY must be configured with at least 32 characters.');
  }

  const expectedDigest = digest(adminKey);
  const sessions = new Map();
  const attempts = new Map();
  const resolvedDataFile = resolve(dataFile);
  let dataQueue = Promise.resolve();

  async function readStore() {
    try {
      const parsed = JSON.parse(await readFile(resolvedDataFile, 'utf8'));
      return {
        announcements: Array.isArray(parsed.announcements) ? parsed.announcements : [],
      };
    } catch (error) {
      if (error.code === 'ENOENT') return { announcements: [] };
      throw error;
    }
  }

  async function updateStore(mutator) {
    const operation = dataQueue.then(async () => {
      const store = await readStore();
      const result = await mutator(store);
      await mkdir(dirname(resolvedDataFile), { recursive: true });
      const temporary = `${resolvedDataFile}.tmp`;
      await writeFile(temporary, JSON.stringify(store, null, 2), { mode: 0o600 });
      await rename(temporary, resolvedDataFile);
      return result;
    });
    dataQueue = operation.catch(() => {});
    return operation;
  }

  function readBearer(request) {
    const authorization = request.headers.authorization ?? '';
    const token = authorization.startsWith('Bearer ') ? authorization.slice(7) : '';
    const key = token ? digest(token).toString('hex') : '';
    const session = sessions.get(key);
    if (!session || session.expiresAt <= now()) {
      sessions.delete(key);
      return null;
    }
    return session;
  }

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

    if (request.method === 'GET' && url.pathname === '/api/v1/announcements') {
      try {
        const store = await readStore();
        const currentTime = now();
        const items = store.announcements
          .filter((item) => item.status === 'published' &&
            (!item.expires_at || Date.parse(item.expires_at) > currentTime))
          .sort((a, b) => Number(b.pinned) - Number(a.pinned) ||
            Date.parse(b.published_at) - Date.parse(a.published_at))
          .map(({ id, revision, title, summary, body, category, level,
            require_manual_read, pinned, published_at, expires_at }) => ({
            id, revision, title, summary, body, category, level,
            require_manual_read, pinned, published_at, expires_at,
          }));
        return sendJson(response, 200, {
          items,
          next_cursor: null,
          unread_count: null,
          protected_unread_count: null,
          read_receipts_available: false,
        }, corsHeaders);
      } catch {
        return sendJson(response, 503, { error: 'announcement_store_unavailable' }, corsHeaders);
      }
    }

    if (request.method === 'POST' && url.pathname === '/api/v1/admin/announcements') {
      const session = readBearer(request);
      if (!session || session.role !== 'admin') {
        return sendJson(response, 401, { error: 'unauthorized' }, corsHeaders);
      }
      let body;
      try {
        body = await readJson(request);
      } catch (error) {
        return sendJson(response, error.statusCode ?? 400, { error: 'invalid_request' }, corsHeaders);
      }
      const title = typeof body.title === 'string' ? body.title.trim() : '';
      const summary = typeof body.summary === 'string' ? body.summary.trim() : '';
      const content = typeof body.body === 'string' ? body.body.trim() : '';
      const category = ['update', 'maintenance', 'activity', 'safety'].includes(body.category)
        ? body.category : null;
      const level = ['normal', 'important', 'critical'].includes(body.level)
        ? body.level : null;
      if (!title || title.length > 120 || !summary || summary.length > 300 ||
          !content || content.length > 20000 || !category || !level) {
        return sendJson(response, 400, { error: 'invalid_announcement' }, corsHeaders);
      }
      const requireManualRead = level !== 'normal' || body.require_manual_read === true;
      const announcement = {
        id: randomBytes(16).toString('hex'),
        revision: 1,
        title,
        summary,
        body: content,
        category,
        level,
        require_manual_read: requireManualRead,
        pinned: body.pinned === true,
        status: 'published',
        published_at: new Date(now()).toISOString(),
        expires_at: typeof body.expires_at === 'string' ? body.expires_at : null,
      };
      try {
        await updateStore((store) => store.announcements.push(announcement));
        return sendJson(response, 201, { announcement }, corsHeaders);
      } catch {
        return sendJson(response, 503, { error: 'announcement_store_unavailable' }, corsHeaders);
      }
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
