import assert from 'node:assert/strict';
import { chromium } from 'playwright';

function makeWav() {
  const sampleCount = 800;
  const dataBytes = sampleCount * 2;
  const buffer = Buffer.alloc(44 + dataBytes);
  buffer.write('RIFF', 0);
  buffer.writeUInt32LE(36 + dataBytes, 4);
  buffer.write('WAVE', 8);
  buffer.write('fmt ', 12);
  buffer.writeUInt32LE(16, 16);
  buffer.writeUInt16LE(1, 20);
  buffer.writeUInt16LE(1, 22);
  buffer.writeUInt32LE(8000, 24);
  buffer.writeUInt32LE(16000, 28);
  buffer.writeUInt16LE(2, 32);
  buffer.writeUInt16LE(16, 34);
  buffer.write('data', 36);
  buffer.writeUInt32LE(dataBytes, 40);
  return buffer;
}

const browser = await chromium.launch({ headless: true });
const page = await browser.newPage({ viewport: { width: 390, height: 844 } });
const pageErrors = [];
page.on('pageerror', (error) => pageErrors.push(error.message));

async function closeNotice() {
  const dialog = page.locator('#appDialog.open');
  await dialog.waitFor({ state: 'visible' });
  await dialog.locator('.app-dialog-actions button').last().click();
  await dialog.waitFor({ state: 'hidden' });
}

async function readUserRecord() {
  return page.evaluate(() => new Promise((resolve, reject) => {
    const request = indexedDB.open('RongYinLocalDB');
    request.onerror = () => reject(request.error);
    request.onsuccess = () => {
      const db = request.result;
      const get = db.transaction('users', 'readonly').objectStore('users').get('main');
      get.onsuccess = () => { resolve(get.result); db.close(); };
      get.onerror = () => { reject(get.error); db.close(); };
    };
  }));
}

try {
  await page.goto('http://127.0.0.1:4173/index.html');
  await page.waitForFunction(() => document.querySelector('#myRongyinId')?.textContent.startsWith('RY-'));
  assert.equal(await page.locator('nav [data-page="music"]').count(), 1);

  // Music import and IndexedDB persistence.
  await page.locator('#musicFiles').setInputFiles({
    name: 'rongyin-smoke.wav',
    mimeType: 'audio/wav',
    buffer: makeWav(),
  });
  await page.waitForFunction(() => document.querySelector('#importStatus')?.textContent.includes('导入完成'));
  assert.match(await page.locator('#musicCount').textContent(), /1 首/);

  // Playlist management now lives on the My page with local music management.
  await page.locator('nav [data-page="me"]').click();

  // Playlist creation and adding the imported song.
  await page.getByRole('button', { name: /新建歌单/ }).click();
  await page.locator('#appDialogInput').fill('自动化测试歌单');
  await page.locator('#appDialogActions button').last().click();
  await page.getByText('自动化测试歌单').waitFor();
  await page.locator('#playlistList').getByRole('button', { name: '添加歌曲' }).click();
  await page.locator('#appDialogInput').fill('0');
  await page.locator('#appDialogActions button').last().click();
  await page.getByText('1 首歌曲').waitFor();

  // Community post, comment and like.
  await page.locator('nav [data-page="community"]').click();
  await page.locator('#postText').fill('绒音自动化测试动态');
  await page.locator('#community').getByRole('button', { name: '发布' }).click();
  await page.getByText('绒音自动化测试动态').waitFor();
  const comment = page.locator('#postList .comment-compose input');
  await comment.fill('自动化评论');
  await comment.press('Enter');
  await page.getByText('自动化评论').waitFor();
  await page.locator('#postList .post-actions button').first().click();
  await page.getByText(/已喜欢/).waitFor();

  // Profile save and explicit QQ privacy opt-in.
  await page.locator('nav [data-page="me"]').click();
  await page.locator('#profileName').fill('绒音 CI 测试');
  await page.locator('#profileQQ').fill('123456789');
  assert.equal(await page.locator('#profileQQPublic').isChecked(), false);
  await page.getByRole('button', { name: '保存资料' }).click();
  await closeNotice();
  let user = await readUserRecord();
  assert.equal(user.qq, '', 'QQ must remain private unless explicitly enabled');

  await page.locator('#profileQQPublic').check();
  await page.getByRole('button', { name: '保存资料' }).click();
  await closeNotice();
  user = await readUserRecord();
  assert.equal(user.qq, '123456789');
  assert.equal(user.qqPublic, true);

  // Local-only friend demo is labelled and can complete its simulated flow.
  await page.locator('#friendSearch').fill('2284473492');
  await page.getByRole('button', { name: '搜索' }).click();
  await page.getByRole('button', { name: '加好友' }).click();
  await closeNotice();
  await page.getByRole('button', { name: '模拟对方同意' }).click();
  await closeNotice();
  assert.match(await page.locator('#friendCount').textContent(), /1/);

  // Level and achievement pages render.
  await page.getByRole('button', { name: '进入 →' }).first().click();
  await page.getByText('全部等级').waitFor();
  await page.getByRole('button', { name: /返回我的/ }).click();
  await page.getByRole('button', { name: '进入 →' }).nth(1).click();
  await page.getByText('待解锁').waitFor();

  // Creator controls update their visible state.
  await page.locator('nav [data-page="create"]').click();
  await page.locator('#pianoRoll .piano-key').first().click();
  assert.equal(await page.locator('#pianoRoll .piano-key.on').count(), 1);
  await page.locator('#beatPlay').click();
  assert.match(await page.locator('#beatPlay').textContent(), /停止/);
  await page.locator('#beatPlay').click();
  assert.match(await page.locator('#beatPlay').textContent(), /播放/);

  // Theme preference and local data survive a reload.
  await page.locator('nav [data-page="me"]').click();
  await page.locator('#themeSelect').selectOption('light');
  assert.equal(await page.locator('html').getAttribute('data-theme'), 'light');

  // Visual effects are independently saved and restored.
  await page.locator('#meteorToggle').uncheck();
  await page.locator('#parallaxToggle').uncheck();
  await page.locator('#reduceMotion').check();
  assert.equal(await page.evaluate(() => localStorage.getItem('rongyin-visual-meteor')), '0');
  assert.equal(await page.evaluate(() => localStorage.getItem('rongyin-visual-parallax')), '0');
  assert.equal(await page.evaluate(() => localStorage.getItem('rongyin-visual-reduce-motion')), '1');
  await page.reload();
  await page.waitForFunction(() => document.querySelector('#musicCount')?.textContent.includes('1'));
  assert.match(await page.locator('#musicCount').textContent(), /1 首/);
  assert.equal(await page.locator('#profileName').inputValue(), '绒音 CI 测试');
  assert.equal(await page.locator('#profileQQPublic').isChecked(), true);
  assert.equal(await page.locator('#meteorToggle').isChecked(), false);
  assert.equal(await page.locator('#parallaxToggle').isChecked(), false);
  assert.equal(await page.locator('#reduceMotion').isChecked(), true);
  assert.equal(await page.locator('html').getAttribute('data-reduce-motion'), 'true');

  // Activity center: local-only draft creation and persistence across reload.
  await page.locator('nav [data-page="activities"]').click();
  await page.locator('#eventTitle').fill('绒音网页活动草稿测试');
  await page.locator('#eventCity').fill('上海');
  await page.locator('#eventStart').fill('2027-01-17T10:00');
  await page.locator('#eventEnd').fill('2027-01-17T18:00');
  await page.getByRole('button', { name: '保存本机草稿' }).click();
  await page.getByText('绒音网页活动草稿测试').waitFor();
  assert.match(await page.locator('#eventDraftCount').textContent(), /1 项/);
  assert.match(await page.locator('#eventDraftList').textContent(), /本机草稿/);
  await page.reload();
  await page.waitForFunction(() => document.querySelector('#eventDraftCount')?.textContent.includes('1'));
  await page.locator('nav [data-page="activities"]').click();
  await page.getByText('绒音网页活动草稿测试').waitFor();
  assert.match(await page.locator('#eventDraftList').textContent(), /本机草稿/);

  assert.deepEqual(pageErrors, [], 'Unexpected uncaught browser errors');
  console.log('Web runtime smoke tests passed: music import, playlists, community, profile privacy, friend demo, levels, achievements, creator controls, theme, visual effects and reload persistence.');
} finally {
  await browser.close();
}
