const test = require('node:test');
const assert = require('node:assert/strict');
const express = require('express');
const { createWorkoutsRouter, selectPlan, validateSets } = require('../routes/workouts');
const { gymDate } = require('../services/member-home');

test('rejects unknown or duplicate custom exercises and invalid set measurements', () => {
  for (const ids of [[], ['missing'], ['row', 'row']]) {
    assert.throws(() => selectPlan({ plan: 'custom', title: 'Test', exerciseIds: ids }), /invalid_plan/);
  }
  for (const sets of [[], [{ reps: 0, weightKg: 0 }], [{ reps: 1, weightKg: -1 }], [{ reps: 2, weightKg: Infinity }]]) {
    assert.throws(() => validateSets(sets), /invalid_sets/);
  }
});

test('member routes save actual sets, resume a partial workout and finish once across retries', async t => {
  const records = new Map([
    ['users/owner', { role: 'member', isActive: true, memberId: '7', credentialVersion: 'v1' }],
    ['members/7', { uid: 'owner', status: 'active', expiresAt: new Date(Date.now() + 86400000) }],
  ]);
  function collection(path) {
    return { doc: id => document(path + '/' + id), orderBy() { return this; }, limit() { return this; },
      get: async () => {
        const docs = [...records.keys()].filter(key => key.startsWith(path + '/')).map(key => ({ data: () => records.get(key) }));
        return { docs, size: docs.length };
      } };
  }
  function document(path) {
    return { path, collection: name => collection(path + '/' + name), get: async () => ({ exists: records.has(path), data: () => records.get(path) }) };
  }
  let queue = Promise.resolve();
  const db = { collection, runTransaction(callback) {
    const run = queue.then(() => callback({
      get: ref => ref.get(), set: (ref, value) => records.set(ref.path, value),
      update: (ref, value) => records.set(ref.path, { ...records.get(ref.path), ...value }),
      create: (ref, value) => { assert.ok(!records.has(ref.path)); records.set(ref.path, value); },
    }));
    queue = run.catch(() => {}); return run;
  } };
  const auth = { verifyIdToken: async () => ({ uid: 'owner', credentialVersion: 'v1' }) };
  const app = express();
  app.use(express.json(), createWorkoutsRouter({ db, auth }));
  const server = await new Promise(resolve => { const s = app.listen(0, '127.0.0.1', () => resolve(s)); });
  t.after(() => new Promise(resolve => server.close(resolve)));
  const request = (path, body) => fetch('http://127.0.0.1:' + server.address().port + path, {
    method: body ? 'POST' : 'GET', headers: { authorization: 'Bearer valid', 'content-type': 'application/json' }, body: JSON.stringify(body),
  });
  const date = gymDate.format(new Date());
  const selection = { plan: 'custom', title: 'Gym day', exerciseIds: ['row', 'curl'], date };
  assert.equal((await request('/start', selection)).status, 200);
  assert.equal((await request('/start', selection)).status, 200);
  assert.equal((await request('/start', { ...selection, plan: 'beginner' })).status, 409);
  const sets = [{ reps: 12, weightKg: 4.5 }, { reps: 8, weightKg: 6 }];
  assert.equal((await request('/log', { date, sets, exerciseId: 'row', uid: 'another' })).status, 200);
  const partial = await (await request('/')).json();
  assert.deepEqual(partial.today.logs.row, sets);
  assert.equal(partial.today.completedExercises, 1);
  assert.deepEqual(partial.custom.exerciseIds, selection.exerciseIds);
  const last = { date, sets, exerciseId: 'curl' };
  const responses = await Promise.all([request('/log', last), request('/log', last)]);
  assert.deepEqual(responses.map(r => r.status), [200, 200]);
  const history = await (await request('/history')).json();
  assert.equal(history.items.length, 1);
  assert.deepEqual(history.items[0].logs, { row: sets, curl: sets });
  assert.equal((await request('/log', { ...last, sets: [{ reps: 1, weightKg: 0 }] })).status, 409);
  records.get('members/7').status = 'suspended';
  assert.equal((await request('/history')).status, 403);
  assert.equal((await request('/log', last)).status, 403);
});
