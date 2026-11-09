const test = require('node:test');
const assert = require('node:assert/strict');
const crypto = require('node:crypto');
const { addCalendarMonths, membershipState, renewMembership, reconcileMember } = require('../services/membership-lifecycle');
const { getAccess } = require('../services/access');
const { validatePlan } = require('../routes/plans');

function fixture(member = {}) {
  const records = new Map([['members/7', { uid: 'u1', status: 'active', startsAt: new Date('2026-01-01Z'), expiresAt: new Date('2026-12-01Z'), ...member }]]);
  const doc = path => ({ path, id: path.split('/').at(-1), collection: name => collection(path + '/' + name), get: async () => snap(path) });
  const collection = path => ({ doc: (id = crypto.randomUUID()) => doc(path + '/' + id) });
  const snap = path => ({ exists: records.has(path), data: () => records.get(path) });
  let queue = Promise.resolve();
  const db = { collection, runTransaction(callback) {
    const run = queue.then(async () => {
      const writes = [];
      const result = await callback({ get: async ref => snap(ref.path),
        update: (ref, data) => writes.push(() => records.set(ref.path, { ...records.get(ref.path), ...data })),
        create: (ref, data) => { if (records.has(ref.path)) throw Error('exists'); writes.push(() => records.set(ref.path, data)); },
      });
      writes.forEach(write => write()); return result;
    }); queue = run.catch(() => {}); return run;
  } };
  return { db, records, ref: doc('members/7'), renewal: { db, id: '7', actor: 'admin1', days: 30, requestId: 'a'.repeat(32), now: new Date('2026-11-09T12:00:00Z') } };
}

test('three calendar months clamp month ends and preserve UTC time', () => {
  assert.equal(addCalendarMonths(new Date('2026-11-30T12:30:00Z'), 3).toISOString(), '2027-02-28T12:30:00.000Z');
  assert.equal(addCalendarMonths(new Date('2023-11-30T12:30:00Z'), 3).toISOString(), '2024-02-29T12:30:00.000Z');
});

test('expiry boundary, future start and suspension restrict access independently', () => {
  const member = { uid: 'u', status: 'active', expiresAt: new Date('2026-12-01Z') };
  assert.equal(membershipState(member, new Date('2026-12-01Z')).status, 'expired');
  assert.equal(membershipState(member, new Date('2026-11-30T23:59:59Z')).remainingDays, 1);
  assert.equal(membershipState({ ...member, startsAt: new Date('2026-11-20Z') }, new Date('2026-11-09Z')).accessAllowed, false);
  assert.equal(membershipState({ ...member, status: 'suspended' }, new Date('2026-11-09Z')).accessAllowed, false);
});

test('early renewal extends current expiry, retries and simultaneous requests apply once', async () => {
  const f = fixture();
  await Promise.all([renewMembership(f.renewal), renewMembership(f.renewal)]);
  assert.equal(f.records.get('members/7').expiresAt.toISOString(), '2026-12-31T00:00:00.000Z');
  assert.equal([...f.records.keys()].filter(k => k.includes('/renewals/')).length, 1);
  await assert.rejects(renewMembership({ ...f.renewal, days: 60 }), /invalid_renewal_request/);
});

test('late renewal restarts today, clears eligibility and preserves suspension', async () => {
  const f = fixture({ expiresAt: new Date('2026-01-01Z'), status: 'suspended', cleanupEligible: true });
  await renewMembership(f.renewal);
  const member = f.records.get('members/7');
  assert.equal(member.startsAt.toISOString(), '2026-11-09T12:00:00.000Z');
  assert.equal(member.expiresAt.toISOString(), '2026-12-09T12:00:00.000Z');
  assert.equal(member.status, 'suspended'); assert.equal(member.cleanupEligible, false);
});

test('renewal of an expired activated member restores access; pending setup stays pending', async () => {
  for (const uid of ['u1', null]) {
    const f = fixture({ expiresAt: new Date('2026-01-01Z'), status: 'expired', uid });
    await renewMembership(f.renewal);
    assert.equal(f.records.get('members/7').status, uid ? 'active' : 'pending_activation');
  }
});

test('selected plans are validated and snapshotted in renewal history', async () => {
  const f = fixture();
  f.records.set('membershipPlans/month', { name: 'Monthly', durationDays: 30, active: false });
  await assert.rejects(renewMembership({ ...f.renewal, planId: 'month' }), /invalid_plan/);
  f.records.get('membershipPlans/month').active = true;
  await assert.rejects(renewMembership({ ...f.renewal, planId: 'month', days: 10 }), /invalid_plan/);
  await renewMembership({ ...f.renewal, planId: 'month' });
  assert.equal(f.records.get('members/7').planName, 'Monthly');
  assert.equal(f.records.get('members/7/renewals/' + 'a'.repeat(32)).planName, 'Monthly');
  assert.throws(() => validatePlan({ name: 'Monthly', durationDays: 0, active: true }), /invalid_plan/);
});

test('reconciliation marks expiry and eligibility without deleting, and is idempotent', async () => {
  const f = fixture({ expiresAt: new Date('2026-08-09T12:00:00Z') });
  assert.equal(await reconcileMember({ ...f, now: f.renewal.now }), true);
  assert.equal(f.records.get('members/7').status, 'expired');
  assert.equal(f.records.get('members/7').cleanupEligible, true);
  assert.equal(await reconcileMember({ ...f, now: f.renewal.now }), false);
  assert.equal(f.records.get('members/7').uid, 'u1');
});

test('reconciliation rereads renewed state; deleting members cannot be renewed or restored by job', async () => {
  const f = fixture({ expiresAt: new Date('2026-01-01Z'), status: 'expired' });
  await renewMembership(f.renewal);
  await reconcileMember({ ...f, now: f.renewal.now });
  assert.equal(f.records.get('members/7').status, 'active');
  assert.equal(f.records.get('members/7').cleanupEligible, false);
  f.records.get('members/7').status = 'deleting';
  await assert.rejects(renewMembership({ ...f.renewal, requestId: 'b'.repeat(32) }), /invalid_member/);
  assert.equal(await reconcileMember(f), false);
});

test('expired member receives only own safe details; stale credentials receive none', async () => {
  const f = fixture({ expiresAt: new Date('2020-01-01Z'), secret: 'private' });
  f.records.set('users/u1', { isActive: true, role: 'member', memberId: '7', credentialVersion: 'v1' });
  const access = await getAccess(f.db, { uid: 'u1', credentialVersion: 'v1' });
  assert.equal(access.allowed, false); assert.equal(access.member.status, 'expired');
  assert.equal(access.member.secret, undefined);
  assert.deepEqual(await getAccess(f.db, { uid: 'u1', credentialVersion: 'old' }), { allowed: false });
});
