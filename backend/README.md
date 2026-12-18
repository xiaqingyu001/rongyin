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

## Rongbao / DeepSeek model gateway

The optional AI chat gateway is documented in [RONGBAO_CHAT.md](./RONGBAO_CHAT.md). Configure `DEEPSEEK_API_KEY` only in the backend host's secret/environment settings. Never add it to this repository, Flutter build arguments, or client assets. The old `RONGBAO_API_KEY` variable remains a compatibility fallback.
