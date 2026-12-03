import test from 'node:test';
import assert from 'node:assert/strict';
import { createAuthServer } from './auth-server.mjs';

const ADMIN_KEY = 'replace-this-with-a-long-random-admin-secret-32chars';

async function withServer(run) {
  const server = createAuthServer({ adminKey: ADMIN_KEY, allowedOrigin: 'https://rongyin.example' });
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
