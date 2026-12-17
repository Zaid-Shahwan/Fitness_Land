'use strict';
// Explicit local-only integration check; never connects to a real project.
const assert = require('node:assert/strict');
const {execFileSync} = require('node:child_process');
const path = require('node:path');
const project = 'demo-fitness-land';
if (process.env.GCLOUD_PROJECT !== project || !/^127\.0\.0\.1:\d+$/.test(process.env.FIRESTORE_EMULATOR_HOST || '')) {
  throw Error('local_demo_emulator_required');
}
const script = path.join(__dirname, 'training-import.js');
const run = args => JSON.parse(execFileSync(process.execPath, [script, ...args], {encoding:'utf8'}));
const preview = run([]);
assert.equal(preview.mode, 'offline-preview');
assert.deepEqual(preview.counts, {exercises:96,equipment:37,templates:5});
const args = ['--apply', `--digest=${preview.digest}`, `--project=${project}`];
const first = run(args);
const second = run(args);
assert.equal(first.inserted + first.skipped, 138);
assert.equal(second.inserted, 0);
assert.equal(second.skipped, 138);
console.log('PASS: local preview-first import; repeated import skips all 138 existing records.');
