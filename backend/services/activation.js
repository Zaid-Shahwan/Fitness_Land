const crypto = require('node:crypto');
const { FieldValue } = require('firebase-admin/firestore');
const { hashPassword, verifyPassword, validPassword } = require('./passwords');
function unavailable() { return Object.assign(new Error('Credentials unavailable'), { code: 'ACTIVATION_UNAVAILABLE' }); }
function dateOf(value) {
  const date = value?.toDate ? value.toDate() : new Date(value ?? NaN);
  return Number.isFinite(date.getTime()) ? date : null;
}
function memberId(input) {
  const id = typeof input === 'string' ? input.trim().toUpperCase() : '';
  if (!/^[A-Z0-9-]{1,30}$/.test(id)) throw unavailable();
  return id;
}
function validCode(data, code, now = Date.now()) {
  const expiry = dateOf(data?.activationCodeExpiresAt);
  if (!expiry || expiry.getTime() <= now || !/^[a-f0-9]{64}$/i.test(data.activationCodeHash ?? '')) return false;
  return crypto.timingSafeEqual(crypto.createHash('sha256').update(code).digest(), Buffer.from(data.activationCodeHash, 'hex'));
}
function inputs(input) {
  const id = memberId(input?.membershipNumber);
  const code = typeof input?.activationCode === 'string' ? input.activationCode.trim().toUpperCase() : '';
  if (!/^[A-F0-9]{32}$/.test(code) || !validPassword(input?.newPassword)) throw unavailable();
  return { id, code, password: input.newPassword };
}
async function activateMember({ db, auth, input }) {
  const id = memberId(input?.membershipNumber);
  const password = input?.newPassword;
  if (typeof input?.temporaryPassword !== 'string' || input.temporaryPassword.trim().toUpperCase() !== id ||
      !validPassword(password) || password.trim().toUpperCase() === id) throw unavailable();
  const ref = db.collection('members').doc(id);
  const secretRef = db.collection('memberActivations').doc(id);
  const proposedUid = crypto.randomUUID();
  const reservation = await db.runTransaction(async (tx) => {
    const [memberSnap, secretSnap] = await Promise.all([tx.get(ref), tx.get(secretRef)]);
    const member = memberSnap.data(); const secret = secretSnap.exists ? secretSnap.data() : member;
    if (!member || member.uid || !['pending_activation', 'expired', 'active'].includes(member.status)) throw unavailable();
    const uid = secret?.activationUid || proposedUid;
    tx.set(secretRef, { activationUid: uid });
    return { uid, fullName: member.fullName };
  });
  const passwordRecord = await hashPassword(password);
  try { await auth.createUser({ uid: reservation.uid, displayName: reservation.fullName }); }
  catch (error) {
    if (error.code !== 'auth/uid-already-exists') throw error;
    if ((await auth.getUser(reservation.uid)).disabled) throw unavailable();
  }
  await db.runTransaction(async (tx) => {
    const userRef = db.collection('users').doc(reservation.uid);
    const credentialRef = db.collection('memberCredentials').doc(id);
    const [memberSnap, secretSnap, profile, credentials] = await Promise.all([tx.get(ref), tx.get(secretRef), tx.get(userRef), tx.get(credentialRef)]);
    const member = memberSnap.data(); const secret = secretSnap.data();
    if (!member || member.uid || !['pending_activation', 'expired', 'active'].includes(member.status) ||
        secret?.activationUid !== reservation.uid || profile.exists || credentials.exists) throw unavailable();
    const now = new Date(); const version = crypto.randomUUID();
    tx.create(userRef, { displayName: reservation.fullName, role: 'member', isActive: true, memberId: id,
      credentialVersion: version, createdAt: now, updatedAt: now,
      ...require('./training/assignments').writeDefault(tx, db, reservation.uid, now) });
    tx.create(credentialRef, { uid: reservation.uid, password: passwordRecord, version, updatedAt: now });
    tx.update(ref, { uid: reservation.uid, status: member.status === 'expired' ? 'expired' : 'active', activatedAt: now, updatedAt: now,
      activationCodeHash: FieldValue.delete(), activationCodeExpiresAt: FieldValue.delete() });
    tx.delete(secretRef);
  });
}
async function loginMember({ db, auth, input }) {
  const id = memberId(input?.membershipNumber);
  const credentials = (await db.collection('memberCredentials').doc(id).get()).data();
  if (!credentials) {
    const member = (await db.collection('members').doc(id).get()).data();
    if (member && !member.uid && ['pending_activation', 'expired', 'active'].includes(member.status) &&
        typeof input?.password === 'string' && input.password.trim().toUpperCase() === id) return { setupRequired: true };
  }
  if (!await verifyPassword(input?.password, credentials?.password)) throw unavailable();
  const [member, profile] = await Promise.all([db.collection('members').doc(id).get(), db.collection('users').doc(credentials.uid).get()]);
  if (member.data()?.uid !== credentials.uid || profile.data()?.role !== 'member' || profile.data()?.memberId !== id ||
      profile.data()?.isActive !== true || profile.data()?.credentialVersion !== credentials.version) throw unavailable();
  if ((await auth.getUser(credentials.uid)).disabled) throw unavailable();
  return { customToken: await auth.createCustomToken(credentials.uid, { credentialVersion: credentials.version }) };
}
async function resetMemberPassword({ db, input }) {
  const { id, code, password } = inputs(input);
  if (password.trim().toUpperCase() === id) throw unavailable();
  const ref = db.collection('members').doc(id);
  const secretRef = db.collection('memberPasswordResets').doc(id);
  const passwordRecord = await hashPassword(password);
  await db.runTransaction(async (tx) => {
    const [member, secret] = await Promise.all([tx.get(ref), tx.get(secretRef)]);
    const uid = member.data()?.uid;
    if (!uid || secret.data()?.uid !== uid || !validCode(secret.data(), code)) throw unavailable();
    const userRef = db.collection('users').doc(uid); const profile = await tx.get(userRef);
    if (profile.exists && (profile.data().role !== 'member' || (profile.data().memberId && profile.data().memberId !== id))) throw unavailable();
    const version = crypto.randomUUID(); const now = new Date();
    tx.set(db.collection('memberCredentials').doc(id), { uid, password: passwordRecord, version, updatedAt: now });
    tx.set(userRef, { ...(profile.data() || {}), role: 'member', memberId: id,
      isActive: profile.exists ? profile.data().isActive === true : true, credentialVersion: version, updatedAt: now });
    tx.delete(secretRef);
    tx.create(ref.collection('audit').doc(), { action: 'password_reset', createdAt: now });
    tx.create(userRef.collection('notifications').doc(), { kind: 'password_reset', createdAt: now });
  });
}
module.exports = { activateMember, loginMember, resetMemberPassword, validCode, dateOf, memberId };
