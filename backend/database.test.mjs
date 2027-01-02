import test from 'node:test';
import assert from 'node:assert/strict';
import {
  applyCoreMigration,
  checkDatabaseReady,
  closeDatabase,
  createPostgresPool,
} from './database.mjs';

test('requires a server-side DATABASE_URL', () => {
  assert.throws(() => createPostgresPool({ connectionString: '' }), /DATABASE_URL/);
});

test('configures a bounded PostgreSQL pool without exposing credentials', () => {
  let received;
  class FakePool {
    constructor(options) { received = options; }
  }
  const pool = createPostgresPool({
    connectionString: 'postgresql://test.invalid/db',
    Pool: FakePool,
  });
  assert.ok(pool instanceof FakePool);
  assert.equal(received.max, 10);
  assert.equal(received.connectionTimeoutMillis, 5000);
  assert.equal(received.connectionString, 'postgresql://test.invalid/db');
});

test('readiness checks the actual database connection', async () => {
  const calls = [];
  const result = await checkDatabaseReady({
    query: async (sql) => { calls.push(sql); return { rows: [{ '?column?': 1 }] }; },
  });
  assert.deepEqual(calls, ['SELECT 1']);
  assert.deepEqual(result, { status: 'ready', database: 'postgresql' });
});

test('applies the core migration under an advisory lock and always releases the client', async () => {
  const calls = [];
  let released = false;
  const client = {
    query: async (sql, params) => { calls.push({ sql, params }); return { rows: [] }; },
    release: () => { released = true; },
  };
  const result = await applyCoreMigration({
    connect: async () => client,
  }, {
    readMigration: async () => '-- 001_initial_core\nSELECT 1;',
  });
  assert.deepEqual(result, { version: '001_initial_core', applied: true });
  assert.match(calls[0].sql, /pg_advisory_lock/);
  assert.equal(calls[1].sql, '-- 001_initial_core\nSELECT 1;');
  assert.match(calls[2].sql, /pg_advisory_unlock/);
  assert.equal(released, true);
});

test('releases the client when migration execution fails', async () => {
  let released = false;
  const client = {
    query: async (sql) => {
      if (sql.includes('pg_advisory_lock')) return { rows: [] };
      throw new Error('migration failed');
    },
    release: () => { released = true; },
  };
  await assert.rejects(
    applyCoreMigration({ connect: async () => client }, {
      readMigration: async () => '-- 001_initial_core\nINVALID;',
    }),
    /migration failed/,
  );
  assert.equal(released, true);
});

test('closes a configured pool', async () => {
  let ended = false;
  await closeDatabase({ end: async () => { ended = true; } });
  assert.equal(ended, true);
});
