import http from 'node:http';

const CHAT_PATH = '/v1/rongbao/chat';
const MAX_BODY_BYTES = 64 * 1024;
const MAX_MESSAGES = 30;
const MAX_MESSAGE_CHARS = 8000;
const RATE_WINDOW_MS = 5 * 60 * 1000;
const MAX_REQUESTS_PER_WINDOW = 12;
const MAX_RATE_RECORDS = 10000;

function sendJson(response, status, payload, headers = {}) {
  response.writeHead(status, {
    'content-type': 'application/json; charset=utf-8',
    'cache-control': 'no-store',
    'x-content-type-options': 'nosniff',
    'referrer-policy': 'no-referrer',
    ...headers,
  });
  response.end(JSON.stringify(payload));
}

async function readJson(request) {
  const chunks = [];
  let totalBytes = 0;
  for await (const chunk of request) {
    const buffer = Buffer.isBuffer(chunk) ? chunk : Buffer.from(chunk);
    totalBytes += buffer.length;
    if (totalBytes > MAX_BODY_BYTES) {
      const error = new Error('Request body too large');
      error.statusCode = 413;
      throw error;
    }
    chunks.push(buffer);
  }
  try {
    const raw = Buffer.concat(chunks, totalBytes).toString('utf8');
    return JSON.parse(raw || '{}');
  } catch {
    const error = new Error('Invalid JSON');
    error.statusCode = 400;
    throw error;
  }
}

function validateMessages(body) {
  if (!Array.isArray(body.messages) || body.messages.length === 0 ||
      body.messages.length > MAX_MESSAGES) {
    return null;
  }

  const messages = [];
  for (const item of body.messages) {
    if (!item || !['user', 'assistant'].includes(item.role) ||
        typeof item.content !== 'string' ||
        item.content.trim().length === 0 ||
        item.content.length > MAX_MESSAGE_CHARS) {
      return null;
    }
    messages.push({ role: item.role, content: item.content.trim() });
  }
  return messages;
}

export function createRongbaoChatServer({
  apiKey = process.env.DEEPSEEK_API_KEY ?? process.env.RONGBAO_API_KEY,
  providerBaseUrl = process.env.RONGBAO_PROVIDER_BASE_URL ?? 'https://api.deepseek.com',
  model = process.env.RONGBAO_MODEL ?? 'deepseek-flash',
  allowedOrigin = process.env.RONGBAO_ALLOWED_ORIGIN,
  fetchImpl = fetch,
  now = () => Date.now(),
  getClientIp = (request) => request.socket.remoteAddress ?? 'unknown',
  maxRateRecords = MAX_RATE_RECORDS,
} = {}) {
  if (typeof apiKey !== 'string' || apiKey.length < 16) {
    throw new Error('DEEPSEEK_API_KEY (or legacy RONGBAO_API_KEY) must be configured on the server.');
  }
  if (typeof allowedOrigin !== 'string' || !allowedOrigin.startsWith('https://')) {
    throw new Error('RONGBAO_ALLOWED_ORIGIN must be an exact HTTPS origin.');
  }

  let configuredOrigin;
  try {
    configuredOrigin = new URL(allowedOrigin);
  } catch {
    throw new Error('RONGBAO_ALLOWED_ORIGIN must be an exact HTTPS origin.');
  }
  if (configuredOrigin.protocol !== 'https:' ||
      configuredOrigin.origin !== allowedOrigin) {
    throw new Error('RONGBAO_ALLOWED_ORIGIN must be an exact HTTPS origin without a path.');
  }

  const providerBase = new URL(providerBaseUrl);
  if (providerBase.protocol !== 'https:' ||
      providerBase.username ||
      providerBase.password ||
      providerBase.search ||
      providerBase.hash) {
    throw new Error('The model provider endpoint must use a clean HTTPS base URL.');
  }
  const rateRecordLimit = Number.isSafeInteger(maxRateRecords) && maxRateRecords > 0
    ? maxRateRecords
    : MAX_RATE_RECORDS;
  const upstreamUrl = new URL(
    'chat/completions',
    providerBase.href.endsWith('/') ? providerBase.href : providerBase.href + '/',
  );
  const requests = new Map();

  const server = http.createServer(async (request, response) => {
    const origin = request.headers.origin;
    if (origin && origin !== allowedOrigin) {
      return sendJson(response, 403, { error: 'origin_not_allowed' });
    }
    const corsHeaders = origin === allowedOrigin
      ? {
          'access-control-allow-origin': allowedOrigin,
          'access-control-allow-methods': 'POST, OPTIONS',
          'access-control-allow-headers': 'content-type',
          'access-control-max-age': '600',
          'vary': 'Origin',
        }
      : {};

    if (request.method === 'OPTIONS') {
      response.writeHead(204, corsHeaders);
      return response.end();
    }

    const url = new URL(request.url ?? '/', 'http://localhost');
    if (request.method === 'GET' && url.pathname === '/healthz') {
      return sendJson(response, 200, { status: 'ok' }, corsHeaders);
    }
    if (request.method !== 'POST' || url.pathname !== CHAT_PATH) {
      return sendJson(response, 404, { error: 'not_found' }, corsHeaders);
    }

    const ip = String(getClientIp(request) ?? 'unknown').slice(0, 128);
    const currentTime = now();
    let record = requests.get(ip);
    if (!record && requests.size >= rateRecordLimit) {
      // Keep the per-IP limiter bounded even when clients rotate source
      // addresses. Expired entries are reclaimed only when capacity is needed.
      for (const [knownIp, knownRecord] of requests) {
        if (currentTime - knownRecord.startedAt >= RATE_WINDOW_MS) {
          requests.delete(knownIp);
        }
      }
      if (requests.size >= rateRecordLimit) {
        return sendJson(response, 503, { error: 'rate_limiter_capacity' }, corsHeaders);
      }
      record = undefined;
    }
    if (record && currentTime - record.startedAt < RATE_WINDOW_MS &&
        record.count >= MAX_REQUESTS_PER_WINDOW) {
      return sendJson(response, 429, { error: 'rate_limited' }, corsHeaders);
    }
    if (!record || currentTime - record.startedAt >= RATE_WINDOW_MS) {
      requests.set(ip, { startedAt: currentTime, count: 0 });
      record = requests.get(ip);
    }
    record.count += 1;

    let body;
    try {
      body = await readJson(request);
    } catch (error) {
      return sendJson(response, error.statusCode ?? 400, { error: 'invalid_request' }, corsHeaders);
    }

    const messages = validateMessages(body);
    if (!messages) {
      return sendJson(response, 400, { error: 'invalid_messages' }, corsHeaders);
    }
    const systemPrompt = typeof body.system_prompt === 'string'
      ? body.system_prompt.slice(0, 8000)
      : '你是绒宝，绒音 APP 内置的 AI 助手。请诚实、清楚地使用中文回复。';
    const upstreamMessages = [
      { role: 'system', content: systemPrompt },
      ...messages,
    ];

    try {
      const upstream = await fetchImpl(upstreamUrl, {
        method: 'POST',
        headers: {
          'content-type': 'application/json',
          authorization: `Bearer ${apiKey}`,
        },
        body: JSON.stringify({
          model,
          messages: upstreamMessages,
          temperature: 0.7,
          max_tokens: 900,
          stream: false,
        }),
        signal: AbortSignal.timeout(45000),
      });

      if (!upstream.ok) {
        return sendJson(response, 502, { error: 'model_provider_unavailable' }, corsHeaders);
      }
      const payload = await upstream.json();
      const reply = payload?.choices?.[0]?.message?.content;
      if (typeof reply !== 'string' || reply.trim().length === 0) {
        return sendJson(response, 502, { error: 'invalid_model_response' }, corsHeaders);
      }
      return sendJson(response, 200, { reply: reply.trim() }, corsHeaders);
    } catch {
      return sendJson(response, 502, { error: 'model_provider_unavailable' }, corsHeaders);
    }
  });

  return server;
}

if (import.meta.url === new URL(process.argv[1] ?? '', 'file:').href) {
  const server = createRongbaoChatServer();
  const port = Number(process.env.PORT ?? 8081);
  server.listen(port, '0.0.0.0', () => {
    process.stdout.write(`Rongbao chat gateway listening on port ${port}\n`);
  });
}
