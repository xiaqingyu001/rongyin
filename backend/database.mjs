import { readFile } from 'node:fs/promises';
import { fileURLToPath } from 'node:url';
import { resolve } from 'node:path';

const MIGRATION_PATH = new URL('./migrations/001_initial_core.sql', import.meta.url);
const MIGRATION_LOCK_ID = '721947203';

export function createPostgresPool({
  connectionString = process.env.DATABASE_URL,
  Pool,
  max = 10,
  idleTimeoutMillis = 30_000,
  connectionTimeoutMillis = 5_000,
  ssl = process.env.DATABASE_SSL === 'require' ? { rejectUnauthorized: true } : undefined,
} = {}) {
  if (typeof connectionString !== 'string' || connectionString.trim() === '') {
    throw new Error('DATABASE_URL must be configured on the server.');
  }
  if (typeof Pool !== 'function') {
    throw new Error('A PostgreSQL Pool constructor is required. Load it from the pg package.');
  }
  return new Pool({
    connectionString,
    max,
    idleTimeoutMillis,
    connectionTimeoutMillis,
    ...(ssl ? { ssl } : {}),
  });
}

export async function checkDatabaseReady(pool) {
  if (!pool || typeof pool.query !== 'function') {
    throw new TypeError('A PostgreSQL-compatible pool is required.');
  }
  await pool.query('SELECT 1');
  return { status: 'ready', database: 'postgresql' };
}

export async function applyCoreMigration(pool, {
  readMigration = () => readFile(MIGRATION_PATH, 'utf8'),
} = {}) {
  if (!pool || typeof pool.connect !== 'function') {
    throw new TypeError('A PostgreSQL pool with connect() is required.');
  }
  const sql = await readMigration();
  if (typeof sql !== 'string' || !sql.includes('001_initial_core')) {
    throw new Error('The core migration file is missing or invalid.');
  }

  const client = await pool.connect();
  let locked = false;
  try {
    await client.query('SELECT pg_advisory_lock($1)', [MIGRATION_LOCK_ID]);
    locked = true;
    await client.query(sql);
    return { version: '001_initial_core', applied: true };
  } finally {
    if (locked) {
      try {
        await client.query('SELECT pg_advisory_unlock($1)', [MIGRATION_LOCK_ID]);
      } catch {
        // Releasing the connection also releases a session-level advisory lock.
      }
    }
    client.release();
  }
}

export async function closeDatabase(pool) {
  if (pool && typeof pool.end === 'function') {
    await pool.end();
  }
}

export async function createConfiguredDatabase(options = {}) {
  let Pool = options.Pool;
  if (!Pool) {
    const pg = await import('pg');
    Pool = pg.Pool;
  }
  return createPostgresPool({ ...options, Pool });
}

if (process.argv[1] && fileURLToPath(import.meta.url) === resolve(process.argv[1])) {
  const { createConfiguredDatabase: createDb, applyCoreMigration: migrate, checkDatabaseReady: ready, closeDatabase: close } = await import('./database.mjs');
  const pool = await createDb();
  try {
    const result = await migrate(pool);
    await ready(pool);
    process.stdout.write(`PostgreSQL migration ready: ${result.version}\n`);
  } finally {
    await close(pool);
  }
}
