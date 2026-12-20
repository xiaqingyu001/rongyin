import assert from 'node:assert/strict';
import { readFileSync } from 'node:fs';

const html = readFileSync(new URL('../index.html', import.meta.url), 'utf8');

assert.match(html, /绒音旧版网页已停用/, 'Legacy entry must clearly identify itself as disabled');
assert.match(html, /请勿修改此文件/, 'Legacy entry must warn against editing');
assert.match(html, /app\//, 'Legacy entry must point developers to the Flutter app directory');
assert.match(html, /app\/build\/web/, 'Legacy entry must identify the Flutter web build output');
assert.doesNotMatch(html, /RongYinLocalDB|VISUAL_STORAGE_KEYS|deviceorientation/, 'Legacy standalone application code must not return');
assert.doesNotMatch(html, /<script\b/i, 'The retired entry must not contain executable application scripts');

console.log('Web static checks passed: legacy entry is a non-executable deployment safety notice.');
