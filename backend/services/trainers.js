const { randomBytes, createHash } = require('node:crypto');
const fail = (code, status = 409) => Object.assign(new Error(code), { code, status });
const validUid = id => typeof id === 'string' && /^[A-Za-z0-9_-]{1,128}$/.test(id);
function inputOf(input) {
  if (!input || Object.keys(input).some(k => !['fullName', 'email'].includes(k))) throw fail('invalid_trainer', 400);
  const fullName = typeof input.fullName === 'string' ? input.fullName.trim() : '';
  const email = typeof input.email === 'string' ? input.email.trim().toLowerCase() : '';
  if (fullName.length < 2 || fullName.length > 100 || /[\x00-\x1f]/.test(fullName) || email.length > 254 || !/^[^\s@]+@[^\s@]+\.[^\s@]+$/.test(email)) throw fail('invalid_trainer', 400);
  return { fullName, email };
}
async function findAuth(auth, uid) {
  try { return await auth.getUser(uid); } catch (e) { if (e.code === 'auth/user-not-found') return null; throw e; }
}
async function trainerRecord(db, uid) {
  if (!validUid(uid)) throw fail('trainer_not_found', 404);
  const ref = db.collection('users').doc(uid);
  const profile = (await ref.get()).data();
  if (profile?.role !== 'trainer') throw fail('trainer_not_found', 404);
  return { ref, profile };
}
function publicTrainer(uid, profile, user) {
  const pendingSetup = profile.setupComplete !== true;
  const disabled = profile.isActive !== true || user?.disabled === true || profile.managementPending === true;
  return { uid, fullName: profile.displayName, email: profile.email,
    status: disabled ? 'disabled' : pendingSetup ? 'pendingSetup' : user?.emailVerified !== true ? 'pendingVerification' : 'active',
    isActive: !disabled, emailVerified: user?.emailVerified === true, setupComplete: !pendingSetup,
    provisioningPending: profile.provisioningPending === true,
    managementPending: profile.managementPending === true, desiredActive: profile.desiredActive ?? null,
    createdAt: profile.createdAt?.toDate?.().toISOString() || profile.createdAt?.toISOString?.() || null,
    lastSignInAt: user?.metadata?.lastSignInTime || null,
  };
}
async function provisionTrainer({ db, auth, input, adminUid }) {
  const { fullName, email } = inputOf(input);
  const key = createHash('sha256').update(email).digest('hex');
  const reservation = db.collection('trainerProvisioning').doc(key);
  const candidateUid = 'trainer_' + randomBytes(18).toString('hex');
  const operation = await db.runTransaction(async tx => {
    const previous = (await tx.get(reservation)).data();
    if (previous) {
      if (previous.email !== email || previous.fullName !== fullName) throw fail('trainer_exists');
      return previous;
    }
    const value = { uid: candidateUid, fullName, email, createdBy: adminUid, createdAt: new Date() };
    tx.create(reservation, value); return value;
  });
  // Never adopt, reset or change the role of a pre-existing Firebase account.
  try {
    const existing = await auth.getUserByEmail(email);
    if (existing.uid !== operation.uid) throw fail('trainer_exists');
  } catch (e) { if (e.code !== 'auth/user-not-found') throw e; }
  let user = await findAuth(auth, operation.uid);
  if (!user) {
    try {
      user = await auth.createUser({ uid: operation.uid, email, displayName: fullName,
        emailVerified: false, password: 'Aa1!' + randomBytes(48).toString('base64url') });
    } catch (e) {
      if (e.code !== 'auth/uid-already-exists') throw e.code === 'auth/email-already-exists' ? fail('trainer_exists') : e;
      user = await auth.getUser(operation.uid);
    }
  }
  if (user.email?.toLowerCase() !== email) throw fail('trainer_exists');
  const ref = db.collection('users').doc(operation.uid);
  await db.runTransaction(async tx => {
    const profile = (await tx.get(ref)).data();
    if (profile) {
      if (profile.role !== 'trainer' || profile.provisioningKey !== key) throw fail('trainer_exists');
      return;
    }
    tx.create(ref, { role: 'trainer', isActive: true, setupComplete: false, displayName: fullName, email,
      provisioningKey: key, createdBy: operation.createdBy, createdAt: new Date(), updatedAt: new Date() });
  });
  return publicTrainer(user.uid, (await ref.get()).data(), user);
}
async function completeTrainerSetup(db, token) {
  // Signed Firebase claims only; a caller-supplied role/body cannot complete setup.
  if (token.firebase?.sign_in_provider !== 'password') return;
  const ref = db.collection('users').doc(token.uid);
  await db.runTransaction(async tx => {
    const p = (await tx.get(ref)).data();
    if (p?.role === 'trainer' && p.isActive === true && !p.managementPending && p.setupComplete !== true) {
      tx.update(ref, { setupComplete: true, setupCompletedAt: new Date() });
    }
  });
}
async function setTrainerActive({ db, auth, uid, active, adminUid }) {
  if (typeof active !== 'boolean') throw fail('invalid_trainer', 400);
  const { ref } = await trainerRecord(db, uid);
  const operationId = randomBytes(18).toString('hex');
  await db.runTransaction(async tx => {
    const p = (await tx.get(ref)).data();
    if (p?.role !== 'trainer') throw fail('trainer_not_found', 404);
    if (p.managementPending && p.desiredActive !== active) throw fail('operation_pending');
    if (p.managementPending && p.managementLeaseUntil > Date.now()) throw fail('operation_pending');
    // Fail closed during any cross-service operation. Retrying the same action is safe.
    tx.update(ref, { isActive: false, managementPending: true, desiredActive: active, managementOperationId: operationId, managementLeaseUntil: Date.now() + 120000, updatedBy: adminUid, updatedAt: new Date() });
  });
  await auth.updateUser(uid, { disabled: !active });
  await auth.revokeRefreshTokens(uid);
  await db.runTransaction(async tx => {
    const p = (await tx.get(ref)).data();
    if (p?.role !== 'trainer' || !p.managementPending || p.desiredActive !== active || p.managementOperationId !== operationId) throw fail('operation_pending');
    tx.update(ref, { isActive: active, managementPending: false, updatedAt: new Date() });
  });
  return publicTrainer(uid, (await ref.get()).data(), await auth.getUser(uid));
}
// Uses Firebase's own email sender. No reset link, OOB code or response body is returned/logged.
function firebaseSetupSender({ apiKey = process.env.FIREBASE_WEB_API_KEY, fetchImpl = fetch,
  emulatorHost = process.env.FIREBASE_AUTH_EMULATOR_HOST } = {}) {
  return async (email, locale) => {
    if (emulatorHost && !/^(127\.0\.0\.1|localhost):\d+$/.test(emulatorHost)) throw fail('setup_email_unavailable', 503);
    if (!emulatorHost && !apiKey) throw fail('setup_email_unavailable', 503);
    const origin = emulatorHost ? `http://${emulatorHost}/identitytoolkit.googleapis.com` : 'https://identitytoolkit.googleapis.com';
    let response;
    try { response = await fetchImpl(`${origin}/v1/accounts:sendOobCode?key=${encodeURIComponent(apiKey || 'demo-key')}`, {
      method: 'POST', headers: { 'Content-Type': 'application/json', 'X-Firebase-Locale': locale === 'ar' ? 'ar' : 'en' },
      body: JSON.stringify({ requestType: 'PASSWORD_RESET', email }), signal: AbortSignal.timeout(15000),
    }); } catch (_) { throw fail('setup_email_unavailable', 503); }
    if (!response.ok) throw fail('setup_email_unavailable', 503);
  };
}
async function sendSetup({ db, auth, uid, sendEmail, locale, now = Date.now() }) {
  const { ref } = await trainerRecord(db, uid);
  const user = await auth.getUser(uid);
  await db.runTransaction(async tx => {
    const p = (await tx.get(ref)).data();
    if (p?.role !== 'trainer' || p.isActive !== true || p.managementPending || user.disabled) throw fail('trainer_disabled');
    if (p.email !== user.email?.toLowerCase()) throw fail('trainer_identity_changed');
    if (now - (p.setupEmailAttemptAt || 0) < 60000) throw fail('email_cooldown', 429);
    tx.update(ref, { setupEmailAttemptAt: now });
  });
  await sendEmail(user.email, locale);
  return { sent: true };
}
module.exports = { provisionTrainer, setTrainerActive, trainerRecord, publicTrainer, completeTrainerSetup, sendSetup, firebaseSetupSender, fail };
