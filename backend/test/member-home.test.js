const test = require('node:test');
const assert = require('node:assert/strict');
const { getMemberHome } = require('../services/member-home');

function fixture() {
  const token = { uid: 'owner', credentialVersion: 'current' };
  const paths = [];
  const records = {
    'users/owner': { role: 'member', isActive: true, memberId: '7', credentialVersion: 'current' },
    'members/7': { uid: 'owner', status: 'active', expiresAt: new Date(Date.now() + 86400000) },
    'users/owner/workoutDays/2026-11-13': { title: 'Strength', totalExercises: 4, completedExercises: 9, privateNote: 'private' },
    'users/owner/workoutSessions': [{ title: 'Walk', completedAt: new Date('2026-11-11Z') }],
    publishedAnnouncements: [{ title: 'Open day', titleAr: 'يوم مفتوح' }, { title: 'Old notice', expiresAt: new Date(0) }],
  };
  function document(path) {
    return { get: async () => { paths.push(path); return { data: () => records[path] }; },
      collection: name => collection(path + '/' + name) };
  }
  function collection(path) {
    return { doc: id => document(path + '/' + id), where() { return this; }, orderBy() { return this; }, limit() { return this; },
      async get() { paths.push(path); return { docs: records[path].map(item => ({ data: () => item })) }; } };
  }
  return { db: { collection }, token, paths };
}

test('dashboard uses the gym date, isolates member records and omits private or expired content', async () => {
  const f = fixture();
  const home = await getMemberHome(f.db, f.token, new Date('2026-11-12T22:00:00Z'));
  assert.deepEqual(home.workout, { title: 'Strength', total: 4, completed: 4 });
  assert.deepEqual(home.announcements, [{ title: 'Open day', titleAr: 'يوم مفتوح' }]);
  assert.deepEqual(home.activity, [{ title: 'Walk', date: '2026-11-11T00:00:00.000Z' }]);
});

test('dashboard denies stale credentials before reading any dashboard collection', async () => {
  const f = fixture();
  assert.equal(await getMemberHome(f.db, { ...f.token, credentialVersion: 'old' }), null);
  assert.deepEqual(f.paths, ['users/owner', 'members/7']);
});
