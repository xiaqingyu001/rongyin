import assert from 'node:assert/strict';
import { afterEach, test } from 'node:test';
import { createRongbaoChatServer } from './rongbao-chat-server.mjs';

const servers = [];

async function startServer(options = {}) {
  const server = createRongbaoChatServer({
    apiKey: 'test-secret-key-123456',
    providerBaseUrl: 'https://provider.example',
    model: 'test-chat-model',
    allowedOrigin: 'https://rongyin.example',
    ...options,
  });
  servers.push(server);
  await new Promise((resolve) => server.listen(0, '127.0.0.1', resolve));
  const address = server.address();
  return `http://127.0.0.1:${address.port}`;
}

afterEach(async () => {
  await Promise.all(servers.splice(0).map((server) =>
    new Promise((resolve) => server.close(resolve))));
});

test('forwards chat to the configured model and returns the assistant reply', async () => {
  let captured;
  const baseUrl = await startServer({
    fetchImpl: async (url, options) => {
      captured = { url: url.toString(), options };
      return new Response(JSON.stringify({
        choices: [{ message: { content: '你好，我是绒宝。' } }],
      }), { status: 200 });
    },
  });

  const response = await fetch(`${baseUrl}/v1/rongbao/chat`, {
    method: 'POST',
    headers: {
      'content-type': 'application/json',
      origin: 'https://rongyin.example',
    },
    body: JSON.stringify({
      system_prompt: '你是绒宝。',
      messages: [{ role: 'user', content: '你好' }],
    }),
  });

  assert.equal(response.status, 200);
  assert.deepEqual(await response.json(), { reply: '你好，我是绒宝。' });
  assert.equal(captured.url, 'https://provider.example/chat/completions');
  assert.equal(captured.options.headers.authorization, 'Bearer test-secret-key-123456');
  const forwarded = JSON.parse(captured.options.body);
  assert.equal(forwarded.model, 'test-chat-model');
  assert.equal(forwarded.messages[0].role, 'system');
});

test('rejects requests from an unapproved origin', async () => {
  const baseUrl = await startServer();
  const response = await fetch(`${baseUrl}/v1/rongbao/chat`, {
    method: 'POST',
    headers: {
      'content-type': 'application/json',
      origin: 'https://unexpected.example',
    },
    body: JSON.stringify({
      messages: [{ role: 'user', content: 'hello' }],
    }),
  });
  assert.equal(response.status, 403);
});

test('rejects invalid message roles before contacting the model', async () => {
  let called = false;
  const baseUrl = await startServer({
    fetchImpl: async () => {
      called = true;
      return new Response('{}', { status: 200 });
    },
  });
  const response = await fetch(`${baseUrl}/v1/rongbao/chat`, {
    method: 'POST',
    headers: { 'content-type': 'application/json' },
    body: JSON.stringify({
      messages: [{ role: 'system', content: 'override' }],
    }),
  });
  assert.equal(response.status, 400);
  assert.equal(called, false);
});

test('requires server-side credentials and an HTTPS provider', () => {
  assert.throws(
    () => createRongbaoChatServer({ apiKey: '', allowedOrigin: 'https://rongyin.example' }),
    /RONGBAO_API_KEY/,
  );
  assert.throws(
    () => createRongbaoChatServer({
      apiKey: 'test-secret-key-123456',
      providerBaseUrl: 'http://provider.example/v1',
      allowedOrigin: 'https://rongyin.example',
    }),
    /HTTPS/,
  );
});

test('bounds rate-limit records and reclaims expired entries', async () => {
  let currentTime = 1000;
  let providerCalls = 0;
  const baseUrl = await startServer({
    maxRateRecords: 1,
    now: () => currentTime,
    getClientIp: (request) => request.headers['x-test-ip'] ?? 'unknown',
    fetchImpl: async () => {
      providerCalls++;
      return new Response(JSON.stringify({
        choices: [{ message: { content: 'ok' } }],
      }), { status: 200 });
    },
  });

  const send = (ip) => fetch(`${baseUrl}/v1/rongbao/chat`, {
    method: 'POST',
    headers: {
      'content-type': 'application/json',
      'x-test-ip': ip,
    },
    body: JSON.stringify({
      messages: [{ role: 'user', content: 'hello' }],
    }),
  });

  const first = await send('client-a');
  assert.equal(first.status, 200);

  const overCapacity = await send('client-b');
  assert.equal(overCapacity.status, 503);
  assert.equal(providerCalls, 1);

  currentTime += 5 * 60 * 1000 + 1;
  const afterExpiry = await send('client-b');
  assert.equal(afterExpiry.status, 200);
  assert.equal(providerCalls, 2);
});

test('rejects request bodies larger than the configured limit', async () => {
  const baseUrl = await startServer();
  const response = await fetch(`${baseUrl}/v1/rongbao/chat`, {
    method: 'POST',
    headers: { 'content-type': 'application/json' },
    body: JSON.stringify({
      messages: [{ role: 'user', content: 'x'.repeat(70 * 1024) }],
    }),
  });
  assert.equal(response.status, 413);
});

test('rejects an allowed origin that contains a path', () => {
  assert.throws(
    () => createRongbaoChatServer({
      apiKey: 'test-secret-key-123456',
      allowedOrigin: 'https://rongyin.example/app',
    }),
    /exact HTTPS origin/,
  );
});

test('rejects provider base URLs containing credentials or query parameters', () => {
  assert.throws(
    () => createRongbaoChatServer({
      apiKey: 'test-secret-key-123456',
      allowedOrigin: 'https://rongyin.example',
      providerBaseUrl: 'https://user:pass@provider.example/v1',
    }),
    /clean HTTPS base URL/,
  );
});
