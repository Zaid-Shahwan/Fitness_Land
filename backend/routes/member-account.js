const express = require('express');
const crypto = require('node:crypto');
const { createVerifiedMiddleware } = require('../services/access');
const { activeMember } = require('../middleware/active-member');
const { createActivationLimiter } = require('../middleware/activation-limit');
const { verifyPassword, hashPassword, validPassword } = require('../services/passwords');
const { dateOf } = require('../services/activation');

const switches = ['reminders', 'renewals', 'announcements', 'privateGreeting'];
function fail(status, code) { throw Object.assign(new Error(code), { status }); }
function profileUpdate(input) {
  if (!input || Array.isArray(input) || !Object.keys(input).length) fail(400, 'invalid_profile');
  const patch = {};
  for (const [key, value] of Object.entries(input)) {
    if (key === 'preferredName' && typeof value === 'string' && value.trim().length <= 80) patch[key] = value.trim();
    else if (switches.includes(key) && typeof value === 'boolean') patch[key] = value;
    else fail(400, 'invalid_profile');
  }
  return patch;
}
async function changePassword({ db, owner, token, input }) {
  const user = (await owner.get()).data();
  const id = user?.memberId;
  if (!id || user.credentialVersion !== token.credentialVersion) fail(403, 'membership_required');
  const { currentPassword, newPassword } = input || {};
  if (!validPassword(newPassword) || newPassword === currentPassword || newPassword.trim().toUpperCase() === id) fail(400, 'invalid_password');
  const ref = db.collection('memberCredentials').doc(id);
  const previous = (await ref.get()).data();
  if (previous?.uid !== token.uid || previous.version !== token.credentialVersion ||
      !await verifyPassword(currentPassword, previous.password)) fail(400, 'invalid_password');
  const password = await hashPassword(newPassword);
  const version = crypto.randomUUID();
  await db.runTransaction(async tx => {
    const [credential, profile] = await Promise.all([tx.get(ref), tx.get(owner)]);
    if (credential.data()?.version !== previous.version || profile.data()?.credentialVersion !== previous.version ||
        profile.data()?.isActive !== true) fail(403, 'membership_required');
    const now = new Date();
    tx.update(ref, { password, version, updatedAt: now });
    tx.update(owner, { credentialVersion: version, updatedAt: now });
    tx.delete(db.collection('memberPasswordResets').doc(id));
    tx.create(owner.collection('notifications').doc(), { kind: 'password_changed', createdAt: now });
  });
}
function createMemberAccountRouter({ db, auth }) {
  const router = express.Router();
  router.use(createVerifiedMiddleware(auth), activeMember(db));
  const handle = fn => async (req, res) => {
    try { res.json(await fn(req)); }
    catch (error) {
      if ([400, 403].includes(error.status)) return res.status(error.status).json({ error: error.message });
      res.status(503).json({ error: 'service_unavailable' });
    }
  };
  router.post('/settings', handle(async req => {
    await req.owner.update(profileUpdate(req.body));
    return { saved: true };
  }));
  router.post('/password', createActivationLimiter(db), handle(async req => {
    await changePassword({ db, owner: req.owner, token: req.user, input: req.body });
    return { changed: true };
  }));
  router.get('/', handle(async req => {
    const profile = (await req.owner.get()).data();
    const preferences = { reminders: profile.reminders !== false, renewals: profile.renewals !== false,
      announcements: profile.announcements !== false, privateGreeting: profile.privateGreeting === true };
    const now = new Date();
    const [personal, news] = await Promise.all([
      req.owner.collection('notifications').orderBy('createdAt', 'desc').limit(50).get(),
      preferences.announcements ? db.collection('publishedAnnouncements').where('publishedAt', '<=', now)
        .orderBy('publishedAt', 'desc').limit(20).get() : { docs: [] },
    ]);
    const notices = [];
    for (const doc of personal.docs) {
      const event = doc.data();
      if (event.kind === 'renewed' && !preferences.renewals) continue;
      notices.push({ ...(event.kind === 'workout_assigned' ? {id:doc.id, programId:event.programId, read:event.readAt!=null} : {}), kind: event.kind, date: dateOf(event.createdAt)?.toISOString(), days: event.days || null });
    }
    for (const doc of news.docs) {
      const item = doc.data();
      if (item.expiresAt && !(dateOf(item.expiresAt) > now)) continue;
      notices.push({ kind: 'announcement', title: item.title || '', titleAr: item.titleAr || '', date: dateOf(item.publishedAt)?.toISOString() });
    }
    notices.sort((a,b) => String(b.date).localeCompare(String(a.date)));
    if (preferences.reminders && req.membership.remainingDays <= 7) notices.unshift({ kind: 'expiry', days: req.membership.remainingDays });
    return { preferences, preferredName: profile.preferredName || '', notices };
  }));
  return router;
}
module.exports = { createMemberAccountRouter, changePassword, profileUpdate };
