import assert from 'node:assert/strict';
import { existsSync, readFileSync } from 'node:fs';

const rootEntry = new URL('../index.html', import.meta.url);
assert.equal(existsSync(rootEntry), false, 'The repository root must not contain a web entry point; GitHub Pages is deployed only by GitHub Actions.');

const workflow = readFileSync(new URL('../.github/workflows/deploy-pages.yml', import.meta.url), 'utf8');
assert.match(workflow, /flutter build web --release/, 'Production web output must be built from Flutter.');
assert.match(workflow, /path: app\/build\/web/, 'Only the Flutter web build may be uploaded to GitHub Pages.');
assert.match(workflow, /uses: actions\/deploy-pages@v4/, 'GitHub Pages must be deployed by the official Actions deploy step.');

console.log('Web static checks passed: no root HTML entry; Flutter Actions is the only configured production web publisher.');
