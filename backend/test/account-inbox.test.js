const test = require('node:test');
const assert = require('node:assert/strict');
const express = require('express');
const createAdminMiddleware = require('../middleware/admin');
const createAdminToolsRouter = require('../routes/admin-tools');
const { createMemberAccountRouter } = require('../routes/member-account');

test('verified admin publishes once and member inbox filters by owner, expiry and preference', async t => {
  const records = new Map([
    ['users/member', { role: 'member', isActive: true, memberId: '7', credentialVersion: 'v' }],
    ['users/admin', { role: 'admin', isActive: true }],
    ['members/7', { uid: 'member', status: 'active', expiresAt: new Date(Date.now() + 2 * 86400000) }],
    ['users/member/notifications/1', { kind: 'password_reset', createdAt: new Date() }],
    ['users/other/notifications/2', { kind: 'reset_code_issued', createdAt: new Date() }],
    ['publishedAnnouncements/old', { title: 'Expired', expiresAt: new Date(0), publishedAt: new Date(0) }],
  ]);
  function collection(path) {
    return { doc(id) {
      const key = path + '/' + id;
      return { key, get: async () => ({ exists: records.has(key), data: () => records.get(key) }),
        update: async patch => records.set(key, { ...records.get(key), ...patch }), collection: name => collection(key + '/' + name) };
    }, orderBy() {return this;}, where() {return this;}, limit() {return this;},
    get: async () => ({ docs: [...records.entries()].filter(([key]) => key.startsWith(path + '/')).map(([, value]) => ({ data: () => value })) }) };
  }
  const db = { collection, runTransaction: fn => fn({ get: ref => ref.get(), create: (ref, data) => records.set(ref.key, data) }) };
  const auth = { verifyIdToken: async uid => ({ uid, email_verified: true, credentialVersion: 'v' }) };
  const app = express();
  app.use(express.json());
  app.use('/account', createMemberAccountRouter({ db, auth }));
  app.use('/admin', createAdminToolsRouter({ db, requireAdmin: createAdminMiddleware({ db, auth }) }));
  const server = await new Promise(resolve => { const s = app.listen(0, '127.0.0.1', () => resolve(s)); });
  t.after(() => new Promise(resolve => server.close(resolve)));
  const request = (uid, path, body) => fetch('http://127.0.0.1:' + server.address().port + path, {
    method: body ? 'POST' : 'GET', headers: { authorization: 'Bearer ' + uid, 'content-type': 'application/json' }, body: JSON.stringify(body),
  });
  const draft = { requestId: 'a'.repeat(32), days: 7, title: 'Gym hours', titleAr: 'ساعات النادي' };
  assert.equal((await request('member', '/admin/announcements', draft)).status, 403);
  for (let attempt = 0; attempt < 2; attempt++) assert.equal((await request('admin', '/admin/announcements', draft)).status, 200);
  const inbox = async () => (await (await request('member', '/account')).json()).notices;
  assert.deepEqual((await inbox()).map(n => n.kind).sort(), ['announcement', 'expiry', 'password_reset']);
  await request('member', '/account/settings', { announcements: false, reminders: false });
  assert.deepEqual((await inbox()).map(n => n.kind), ['password_reset']);
});
