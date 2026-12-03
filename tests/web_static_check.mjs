import assert from 'node:assert/strict';
import { readFileSync } from 'node:fs';
import vm from 'node:vm';

const html = readFileSync(new URL('../index.html', import.meta.url), 'utf8');
const ids = [...html.matchAll(/\bid=["']([^"']+)["']/g)].map((match) => match[1]);
assert.equal(new Set(ids).size, ids.length, 'HTML contains duplicate IDs');

const idSet = new Set(ids);
const selectors = [...html.matchAll(/\$\(["']([^"']+)["']\)/g)].map((match) => match[1]);
const missing = [...new Set(selectors.filter((id) => !idSet.has(id)))];
assert.deepEqual(missing, [], 'JavaScript references missing HTML IDs');

const script = html.match(/<script>([\s\S]*?)<\/script>/i);
assert.ok(script, 'Expected one inline application script');
new vm.Script(script[1], { filename: 'rongyin-inline.js' });

const pages = new Set([...html.matchAll(/<section[^>]*class=["'][^"']*\bpage\b[^"']*["'][^>]*id=["']([^"']+)["']/g)].map((match) => match[1]));
const navTargets = [...html.matchAll(/data-page=["']([^"']+)["']/g)].map((match) => match[1]);
for (const target of navTargets) assert.ok(pages.has(target), 'Navigation target not found: ' + target);

assert.match(html, /RongYinLocalDB/, 'Expected the existing local database to remain intact');
assert.match(html, /本地演示/, 'Local-only demo state must remain clearly labelled');
assert.match(html, /VISUAL_STORAGE_KEYS/, 'Visual preferences must have stable storage keys');
assert.match(html, /saveVisualPreference/, 'Visual preference changes must be persisted');
assert.match(html, /--window-mask-blur/, 'Modal surfaces must share a mask blur token');
assert.match(html, /window.removeEventListener\("deviceorientation",handleDeviceOrientation\)/, 'Motion listener must be removable');
assert.doesNotMatch(html, /addEventListener\("change",\(\)=>\{\}\)/, 'Visual controls must not use empty handlers');
console.log('Web static checks passed: ' + ids.length + ' unique IDs, ' + selectors.length + ' static DOM selectors, ' + navTargets.length + ' navigation targets.');
