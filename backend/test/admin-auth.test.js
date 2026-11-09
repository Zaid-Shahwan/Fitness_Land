const test = require('node:test');
const assert = require('node:assert/strict');
const createAdminMiddleware = require('../middleware/admin');
const { getAccess } = require('../services/access');

function database(profile) {
  return { collection: () => ({ doc: () => ({ get: async () => ({
    exists: !!profile, data: () => profile,
  }) }) }) };
}

async function authorize({ verified = true, profile = { role: 'admin', isActive: true }, header = 'Bearer token' } = {}) {
  const calls = [];
  const auth = { verifyIdToken: async (...args) => {
    calls.push(args);
    return { uid: 'admin1', email_verified: verified };
  } };
  const res = { status(code) { this.code = code; return this; }, json(body) { this.body = body; return this; } };
  let passed = false;
  await createAdminMiddleware({ auth, db: database(profile) })(
    { headers: { authorization: header } }, res, () => { passed = true; },
  );
  return { calls, res, passed };
}

test('verified active admin passes with revoked-token checking enabled', async () => {
  const result = await authorize();
  assert.equal(result.passed, true);
  assert.deepEqual(result.calls, [['token', true]]);
});

test('unverified admin cannot use admin endpoints or obtain session access', async () => {
  const result = await authorize({ verified: false });
  assert.equal(result.passed, false);
  assert.equal(result.res.code, 403);
  assert.equal(result.res.body.error, 'verification_required');
  assert.deepEqual(await getAccess(database({ role: 'admin', isActive: true }), { uid: 'admin1', email_verified: false }),
    { allowed: false, role: 'admin', requiresVerification: true });
});

test('verified email alone does not grant admin privileges', async () => {
  for (const profile of [null, { role: 'member', isActive: true }, { role: 'admin', isActive: false }]) {
    const result = await authorize({ profile });
    assert.equal(result.passed, false);
    assert.equal(result.res.code, 403);
  }
});

test('malformed bearer headers are rejected before token verification', async () => {
  for (const header of ['', 'Basic token', 'Bearer token extra', 'Bearer  token']) {
    const result = await authorize({ header });
    assert.equal(result.res.code, 401);
    assert.equal(result.passed, false);
    assert.deepEqual(result.calls, []);
  }
});
