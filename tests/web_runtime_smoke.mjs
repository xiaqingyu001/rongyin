import assert from 'node:assert/strict';
import { chromium } from 'playwright';

// The repository root intentionally has no HTML entry point. The production
// app is built from app/ (Flutter) and published from app/build/web by Actions.
const browser = await chromium.launch({ headless: true });
const page = await browser.newPage({ viewport: { width: 390, height: 844 } });
const pageErrors = [];
page.on('pageerror', (error) => pageErrors.push(error.message));

try {
  const response = await page.goto('http://127.0.0.1:4173/index.html');
  assert.equal(response?.status(), 404, 'The repository root must not serve a legacy web app or placeholder page.');
  assert.deepEqual(pageErrors, [], 'Unexpected uncaught browser errors');
  console.log('Web runtime smoke test passed: no legacy root web entry is served.');
} finally {
  await browser.close();
}
