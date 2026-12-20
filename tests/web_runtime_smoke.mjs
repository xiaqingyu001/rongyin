import assert from 'node:assert/strict';
import { chromium } from 'playwright';

// The root HTML is deliberately retired. The production application is built
// from app/ (Flutter) and deployed from app/build/web by GitHub Actions.
// This smoke test protects the warning page from accidentally becoming an app.
const browser = await chromium.launch({ headless: true });
const page = await browser.newPage({ viewport: { width: 390, height: 844 } });
const pageErrors = [];
page.on('pageerror', (error) => pageErrors.push(error.message));

try {
  await page.goto('http://127.0.0.1:4173/index.html');
  await page.waitForLoadState('domcontentloaded');

  assert.equal(await page.title(), '绒音｜旧版入口已停用');
  await page.getByRole('heading', { name: '绒音旧版网页已停用' }).waitFor();
  await page.getByText(/请勿修改此文件，也不要将仓库根目录配置为 GitHub Pages 发布目录/).waitFor();
  await page.getByText(/app\/build\/web/).waitFor();

  // Legacy app selectors must not silently reappear in the retired entry.
  assert.equal(await page.locator('#musicFiles, #myRongyinId, #postText, #pianoRoll').count(), 0);
  assert.deepEqual(pageErrors, [], 'Unexpected uncaught browser errors');

  console.log('Web runtime smoke test passed: retired root entry displays the deployment safety notice; Flutter app remains the only production UI.');
} finally {
  await browser.close();
}
