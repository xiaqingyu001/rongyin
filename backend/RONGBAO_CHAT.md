# Rongbao model gateway

This service is the server-side model adapter used by the Flutter Rongbao chat UI.
It currently speaks the OpenAI-compatible Chat Completions protocol, so the
upstream model can be changed through server configuration without changing
the app's chat UI or Rongbao personality layer.

## Configuration

Set these variables on the server only:

- `DEEPSEEK_API_KEY`: DeepSeek API key. This is the preferred variable name. The legacy `RONGBAO_API_KEY` is still accepted as a fallback.
- `RONGBAO_PROVIDER_BASE_URL`: HTTPS OpenAI-compatible API base URL; defaults to `https://api.deepseek.com`.
- `RONGBAO_MODEL`: model identifier; defaults to `deepseek-flash`.
- `RONGBAO_ALLOWED_ORIGIN`: exact HTTPS web origin allowed by CORS.
- `PORT`: optional; defaults to `8081`.

Never put the upstream API key in Flutter, web assets, GitHub source, build
arguments, or a message to ChatGPT. The app calls this gateway; only this
server sends the provider credential upstream.

## Run

Requires Node.js 20 or newer and a deployed HTTPS reverse proxy:

```sh
RONGBAO_API_KEY='server-side-secret' \
RONGBAO_PROVIDER_BASE_URL='https://api.deepseek.com/v1' \
RONGBAO_MODEL='deepseek-chat' \
RONGBAO_ALLOWED_ORIGIN='https://your-rongyin-web-origin.example' \
node backend/rongbao-chat-server.mjs
```

The Flutter app must be built with the non-secret gateway origin:

```sh
flutter build apk --dart-define=RONGBAO_API_BASE_URL=https://your-rongyin-api.example
```

## Endpoint

- `POST /v1/rongbao/chat`
- Request: `{"system_prompt":"...","messages":[{"role":"user","content":"..."}]}`
- Response: `{"reply":"..."}`

The gateway validates message roles and lengths, limits request size and
per-IP request frequency, uses HTTPS to contact the model provider, and does
not persist or log conversation bodies. The model provider still receives the
conversation content required to generate a reply; disclose that in the app
before enabling cloud conversations.

## Deployment warning

This is an initial gateway foundation, not a public-production deployment.
It currently has IP-based rate limiting but no user authentication, per-account
quota, billing controls, or distributed rate-limit storage. Do not expose it
as an unrestricted public endpoint. Before public launch, connect it to
Rongyin's user authentication, enforce account quotas, add abuse monitoring,
and review privacy/retention requirements. CORS is not authentication.
