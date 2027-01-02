# RongYin administrator authentication API

This small Node.js API is the server-side authority for the temporary single-administrator phase.

## Configuration

Set these environment variables on the server (never in Flutter, the Web bundle, GitHub source, or a public client):

- `RONGYIN_ADMIN_KEY`: a randomly generated secret with at least 32 characters.
- `RONGYIN_ALLOWED_ORIGIN`: exact HTTPS origin of the deployed RongYin web client, e.g. `https://xiaqingyu001.github.io`.
- `PORT`: optional; defaults to `8080`.

Keep the API behind HTTPS. Do not expose this service over plain public HTTP. The Android/iOS clients should also use an HTTPS API origin.

## Run

Requires Node.js 20 or newer:

```sh
RONGYIN_ADMIN_KEY='use-a-long-random-secret-here' \
RONGYIN_ALLOWED_ORIGIN='https://xiaqingyu001.github.io' \
node backend/auth-server.mjs
```

## Configure the Flutter client

Build the Flutter app with the public HTTPS API origin (this is an address, not a secret):

```sh
flutter build apk --dart-define=RONGYIN_API_BASE_URL=https://api.example.com
```

The GitHub Actions build will need the same non-secret API origin configured as a repository variable before a usable login build is produced. Do not put the administrator key in this build argument.

## Endpoints

- `POST /api/v1/auth/admin/login` — body `{"admin_key":"..."}`; returns a short-lived in-memory admin bearer token.
- `GET /api/v1/auth/session` — validates the bearer token.
- `POST /api/v1/auth/logout` — revokes the bearer token.
- `GET /healthz` — health check.
- Registration is intentionally not implemented; unknown registration paths return 404.

Failed logins are rate-limited (5 attempts per source IP per 15 minutes). Tokens expire after 12 hours and are invalidated when the process restarts. Sessions are held in memory, so this is an initial single-instance test service, not yet a multi-instance production identity system.

## Security notes

- The admin key is only compared on the server using a constant-time digest comparison.
- Only the configured administrator key can receive the `admin` role.
- No public registration, user role, or password recovery route exists.
- Configure a long random key out-of-band. Never send it in chat or commit it to the repository.
- Before public launch, add persistent session storage, audit logging, backup/recovery, stronger proxy-aware rate limiting, and a reviewed deployment configuration.


## Announcement publishing API (initial server phase)

The same service now supports a durable announcement feed and administrator-only publishing.

Set `RONGYIN_DATA_FILE` to a writable persistent path on the server. The default is `./data/rongyin.json`. Ensure the directory is on a persistent volume and included in a secure backup plan; do not place it in a public static directory.

Endpoints:

- `GET /api/v1/announcements` — returns published, non-expired announcements. This feed is public content and contains no user-specific read state.
- `POST /api/v1/admin/announcements` — requires an administrator bearer token from `POST /api/v1/auth/admin/login`. Body fields: `title`, `summary`, `body`, `category` (`update`, `maintenance`, `activity`, `safety`), `level` (`normal`, `important`, `critical`), optional `pinned`, optional ISO `expires_at`.

Any announcement with `level=important` or `level=critical` is automatically marked `require_manual_read=true`; clients must never include it in bulk-read operations.

This is an initial single-process JSON-file store, not a multi-instance production database. Use one server instance with a persistent private volume until a transactional database migration is deployed. The public feed explicitly reports `read_receipts_available=false`: per-user acknowledgements and personal violation notices remain unavailable until ordinary-user authentication and per-user database records are implemented. Do not claim cross-device read synchronization yet.
