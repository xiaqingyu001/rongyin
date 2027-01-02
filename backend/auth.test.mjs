import test from 'node:test';
import assert from 'node:assert/strict';
import { mkdtemp, rm } from 'node:fs/promises';
import { tmpdir } from 'node:os';
import { join } from 'node:path';
import { createAuthServer } from './auth-server.mjs';

const ADMIN_KEY = 'replace-this-with-a-long-random-admin-secret-32chars';

async function withServer(run, options = {}) {
  const server = createAuthServer({
    adminKey: ADMIN_KEY,
    allowedOrigin: 'https://rongyin.example',
    ...options,
  });
  await new Promise((resolve) => server.listen(0, '127.0.0.1', resolve));
  const address = server.address();
  const base = `http://127.0.0.1:${address.port}`;
  try {
    await run(base);
  } finally {
    await new Promise((resolve, reject) => server.close((error) => error ? reject(error) : resolve()));
  }
}

test('requires a strong admin key at startup', () => {
  assert.throws(() => createAuthServer({ adminKey: 'short' }), /at least 32 characters/);
});

test('only the configured administrator key can create an admin session', async () => {
  await withServer(async (base) => {
    const denied = await fetch(`${base}/api/v1/auth/admin/login`, {
      method: 'POST',
      headers: { 'content-type': 'application/json' },
      body: JSON.stringify({ admin_key: 'wrong-key' }),
    });
    assert.equal(denied.status, 401);

    const accepted = await fetch(`${base}/api/v1/auth/admin/login`, {
      method: 'POST',
      headers: { 'content-type': 'application/json' },
      body: JSON.stringify({ admin_key: ADMIN_KEY }),
    });
    assert.equal(accepted.status, 200);
    const session = await accepted.json();
    assert.equal(session.role, 'admin');
    assert.ok(session.access_token);

    const checked = await fetch(`${base}/api/v1/auth/session`, {
      headers: { authorization: `Bearer ${session.access_token}` },
    });
    assert.deepEqual(await checked.json(), { authenticated: true, role: 'admin' });

    const loggedOut = await fetch(`${base}/api/v1/auth/logout`, {
      method: 'POST',
      headers: { authorization: `Bearer ${session.access_token}` },
    });
    assert.equal(loggedOut.status, 200);

    const afterLogout = await fetch(`${base}/api/v1/auth/session`, {
      headers: { authorization: `Bearer ${session.access_token}` },
    });
    assert.equal(afterLogout.status, 401);
  });
});

test('registration endpoint is not available', async () => {
  await withServer(async (base) => {
    const response = await fetch(`${base}/api/v1/auth/register`, { method: 'POST' });
    assert.equal(response.status, 404);
  });
});

test('browser origins must match the configured origin', async () => {
  await withServer(async (base) => {
    const response = await fetch(`${base}/api/v1/auth/admin/login`, {
      method: 'POST',
      headers: {
        origin: 'https://untrusted.example',
        'content-type': 'application/json',
      },
      body: JSON.stringify({ admin_key: ADMIN_KEY }),
    });
    assert.equal(response.status, 403);
  });
});


test('public announcement feed exposes only published non-expired announcements', async () => {
  const directory = await mkdtemp(join(tmpdir(), 'rongyin-announcements-'));
  const dataFile = join(directory, 'store.json');
  try {
    await withServer(async (base) => {
      const login = await fetch(`${base}/api/v1/auth/admin/login`, {
        method: 'POST',
        headers: { 'content-type': 'application/json' },
        body: JSON.stringify({ admin_key: ADMIN_KEY }),
      });
      const { access_token } = await login.json();
      const created = await fetch(`${base}/api/v1/admin/announcements`, {
        method: 'POST',
        headers: {
          authorization: `Bearer ${access_token}`,
          'content-type': 'application/json',
        },
        body: JSON.stringify({
          title: '维护通知',
          summary: '服务器将进行维护',
          body: '请留意服务维护安排。',
          category: 'maintenance',
          level: 'critical',
        }),
      });
      assert.equal(created.status, 201);
      const payload = await created.json();
      assert.equal(payload.announcement.require_manual_read, true);

      const feed = await fetch(`${base}/api/v1/announcements`);
      assert.equal(feed.status, 200);
      const result = await feed.json();
      assert.equal(result.items.length, 1);
      assert.equal(result.items[0].level, 'critical');
      assert.equal(result.items[0].require_manual_read, true);
      assert.equal(result.read_receipts_available, false);
    }, { dataFile });
  } finally {
    await rm(directory, { recursive: true, force: true });
  }
});

test('announcement publishing requires admin authentication and validates severity', async () => {
  const directory = await mkdtemp(join(tmpdir(), 'rongyin-announcements-'));
  try {
    await withServer(async (base) => {
      const denied = await fetch(`${base}/api/v1/admin/announcements`, {
        method: 'POST',
        headers: { 'content-type': 'application/json' },
        body: JSON.stringify({}),
      });
      assert.equal(denied.status, 401);

      const login = await fetch(`${base}/api/v1/auth/admin/login`, {
        method: 'POST',
        headers: { 'content-type': 'application/json' },
        body: JSON.stringify({ admin_key: ADMIN_KEY }),
      });
      const { access_token } = await login.json();
      const invalid = await fetch(`${base}/api/v1/admin/announcements`, {
        method: 'POST',
        headers: {
          authorization: `Bearer ${access_token}`,
          'content-type': 'application/json',
        },
        body: JSON.stringify({
          title: '测试',
          summary: '测试',
          body: '测试',
          category: 'maintenance',
          level: 'unknown',
        }),
      });
      assert.equal(invalid.status, 400);
    }, { dataFile: join(directory, 'store.json') });
  } finally {
    await rm(directory, { recursive: true, force: true });
  }
});
