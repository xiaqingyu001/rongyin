# RongYin backend foundation

The current Node.js API remains a temporary single-administrator test service. It is **not** a public user-account backend and is not production-ready.

## Current administrator API

### Configuration

Set these environment variables on the server (never in Flutter, the Web bundle, GitHub source, or a public client):

- `RONGYIN_ADMIN_KEY`: a randomly generated secret with at least 32 characters.
- `RONGYIN_ALLOWED_ORIGIN`: exact HTTPS origin of the deployed RongYin web client, e.g. `https://xiaqingyu001.github.io`.
- `PORT`: optional; defaults to `8080`.

Keep the API behind HTTPS. Do not expose this service over plain public HTTP. Android/iOS clients should also use an HTTPS API origin.

### Run

Requires Node.js 20 or newer:

```sh
RONGYIN_ADMIN_KEY='use-a-long-random-secret-here' \
RONGYIN_ALLOWED_ORIGIN='https://xiaqingyu001.github.io' \
node backend/auth-server.mjs
```

### Configure the Flutter client

Build the Flutter app with the public HTTPS API origin (this is an address, not a secret):

```sh
flutter build apk --dart-define=RONGYIN_API_BASE_URL=https://api.example.com
```

The GitHub Actions build will need the same non-secret API origin configured as a repository variable before a usable login build is produced. Do not put the administrator key in this build argument.

### Endpoints

- `POST /api/v1/auth/admin/login` — body `{"admin_key":"..."}`; returns a short-lived in-memory admin bearer token.
- `GET /api/v1/auth/session` — validates the bearer token.
- `POST /api/v1/auth/logout` — revokes the bearer token.
- `GET /healthz` — health check.
- Registration is intentionally not implemented; unknown registration paths return 404.

Failed logins are rate-limited (5 attempts per source IP per 15 minutes). Tokens expire after 12 hours and are invalidated when the process restarts. Sessions are held in memory, so this is an initial single-instance test service, not a multi-instance identity system.

## PostgreSQL schema foundation

`migrations/001_initial_core.sql` defines the first relational schema for:

- users, profiles, persistent-session records, and follows;
- community posts/comments and moderation states;
- announcements and per-user read receipts;
- third-party music-provider account metadata and playlist-import jobs;
- together-listening sessions, membership, and revisioned playback snapshots;
- moderation reports and append-only audit events.

The migration targets PostgreSQL 13+ and uses `gen_random_uuid()`. Review and back up the target database before applying it:

```sh
psql "$DATABASE_URL" -v ON_ERROR_STOP=1 -f backend/migrations/001_initial_core.sql
```

The Node.js backend now includes a PostgreSQL connection-pool adapter and a migration runner in `database.mjs`. It requires the `pg` dependency declared in `backend/package.json`, reads `DATABASE_URL` only on the server, uses bounded pool settings, checks readiness with `SELECT 1`, and serializes migration execution with a PostgreSQL advisory lock.

Install and run the migration explicitly after provisioning and backing up the target database:

```sh
npm --prefix backend install --no-audit --no-fund
DATABASE_URL='postgresql://…' npm --prefix backend run migrate
```

Set `DATABASE_SSL=require` when the database endpoint requires TLS with certificate verification. Do not disable certificate verification to work around an invalid deployment certificate. The migration runner is intentionally an explicit deployment command; it does not run automatically during API startup.

The current administrator auth server and Rongbao service are **not yet wired to this pool**, and the schema is not yet used by public user, community, announcement, playlist-import, or together-listening handlers. Do not treat those features as database-backed or production-ready until their API handlers, authorization checks, integration tests, and deployment are complete.

### Data protection boundaries

- Provider-account rows store provider identifiers, account state, and declared capabilities only. Never store third-party passwords, cookies, access tokens, refresh tokens, or short-lived media URLs in this schema.
- Object storage is not configured. Profile avatars and future uploads must use a private object store with generated object keys, size/type validation, malware/content review, and short-lived authorized access; do not store public upload URLs as trusted identifiers.
- Password hashes, when user authentication is implemented, must use a reviewed password-hashing scheme with per-password salts and operationally managed parameters. Never store plaintext passwords.
- Apply authorization in server handlers, not only in client UI. Enforce ownership, moderation state, rate limits, request-size limits, and audit events server-side.
- Backups, retention/deletion workflows, encryption/key management, monitoring, incident response, and a reviewed deployment topology are still required before public launch.

## Security notes

- The administrator key is compared on the server using a constant-time digest comparison.
- Only the configured administrator key can receive the `admin` role.
- No public registration, user role, or password recovery route exists.
- Configure secrets out-of-band. Never send them in chat or commit them to the repository.
- The API must be deployed behind a correctly configured HTTPS reverse proxy. Proxy-derived client IPs must not be trusted until the proxy boundary is explicitly configured.
