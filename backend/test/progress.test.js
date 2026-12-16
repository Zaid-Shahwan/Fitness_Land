const test = require('node:test');
const assert = require('node:assert/strict');
const express = require('express');
const { createProgressRouter, summarizeSession, validDate, measurementValues } = require('../routes/progress');

test('progress calculations use actual sets and preserve bodyweight exercises', () => {
  const result = summarizeSession({ date: '2026-11-02', logs: {
    row: [{ reps: 8, weightKg: 25 }, { reps: 12, weightKg: 20 }],
    pushup: [{ reps: 10, weightKg: 0 }],
  } });
  assert.deepEqual(result.performance, { row: { reps: 20, maxKg: 25 }, pushup: { reps: 10, maxKg: 0 } });
  assert.throws(() => validDate('2026-02-30', '2026-11-12'));
  assert.throws(() => validDate('2026-11-13', '2026-11-12'));
  for (const values of [{}, { role: 1 }, { waistCm: -1 }, { weightKg: Infinity }]) {
    assert.throws(() => measurementValues(values));
  }
});

test('progress routes isolate members, reject admin access and detect stale edits', async t => {
  const records = new Map();
  for (const uid of ['a', 'b']) {
    const id = uid.toUpperCase();
    records.set('users/' + uid, { role: 'member', isActive: true, credentialVersion: 'v1', memberId: id });
    records.set('members/' + id, { uid, status: 'active', expiresAt: new Date(Date.now() + 86400000) });
  }
  records.set('users/admin', { role: 'admin', isActive: true });
  function collection(path) {
    let from = '', until = '~';
    return {
      doc(id) {
        const key = path + '/' + id;
        return { key, get: async () => ({ data: () => records.get(key) }), collection: name => collection(key + '/' + name) };
      },
      orderBy() { return this; }, where() { return this; },
      startAt(date) { from = date; return this; }, endAt(date) { until = date; return this; },
      async get() {
        return { docs: [...records].filter(([key]) => key.startsWith(path + '/')).map(([key, data]) =>
          ({ id: key.split('/').at(-1), data: () => data })).filter(doc => doc.id >= from && doc.id <= until) };
      },
    };
  }
  const db = { collection, runTransaction: callback => callback({ get: ref => ref.get(), set: (ref, value) => records.set(ref.key, value) }) };
  const auth = { verifyIdToken: async uid => ({ uid, credentialVersion: 'v1', email_verified: true }) };
  const app = express();
  app.use(express.json(), createProgressRouter({ db, auth }));
  const server = await new Promise(resolve => { const s = app.listen(0, '127.0.0.1', () => resolve(s)); });
  t.after(() => new Promise(resolve => server.close(resolve)));
  const call = (uid, path, body) => fetch('http://127.0.0.1:' + server.address().port + path, {
    method: body ? 'POST' : 'GET', headers: { authorization: 'Bearer ' + uid, 'content-type': 'application/json' }, body: JSON.stringify(body),
  });
  const first = { date: '2024-01-15', version: 0, values: { weightKg: 75, waistCm: 85 }, uid: 'b' };
  const range = '/?start=2024-01-01&end=2024-01-31&uid=a';
  assert.equal((await call('a', '/measurement', first)).status, 200);
  assert.equal((await call('a', '/measurement', first)).status, 200);
  const edited = { ...first, version: 1, values: { weightKg: 74 } };
  assert.equal((await call('a', '/measurement', edited)).status, 200);
  assert.equal((await call('a', '/measurement', { ...edited, values: { weightKg: 73 } })).status, 409);
  assert.equal((await call('a', '/goals', { goals: ['Train twice a week'], version: 0 })).status, 200);
  const own = await (await call('a', range)).json();
  assert.deepEqual(own.measurements, [{ date: first.date, version: 2, data: edited.values }]);
  assert.deepEqual(own.goals.data, ['Train twice a week']);
  const other = await (await call('b', range)).json();
  assert.deepEqual(other.measurements, []);
  assert.deepEqual(other.goals.data, []);
  assert.equal((await call('admin', range)).status, 403);
  assert.equal((await call('admin', '/measurement', first)).status, 403);
  records.get('members/A').status = 'expired';
  assert.equal((await call('a', range)).status, 403);
});
