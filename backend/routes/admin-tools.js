const express = require('express');
const { FieldPath } = require('firebase-admin/firestore');
const { safeMember, effectiveStatus, newCode } = require('../services/member-import-data');
const { dateOf } = require('../services/activation');
const { renewMembership, membershipState } = require('../services/membership-lifecycle');
function createAdminToolsRouter({ db, requireAdmin }) {
  const router = express.Router();
  router.use(requireAdmin);
  router.use((req, res, next) => { res.set('Cache-Control', 'no-store'); next(); });
  const wrap = (handler) => async (req, res) => {
    try { await handler(req, res); }
    catch (error) { res.status(error.message.startsWith('invalid_') || error.message === 'activation_in_progress' ? 400 : 503).json({
      error: error.message.startsWith('invalid_') || error.message === 'activation_in_progress' ? error.message : 'service_unavailable',
    }); }
  };
  router.post('/announcements', wrap(async (req, res) => {
    const { requestId, title, titleAr, days } = req.body || {};
    if (typeof requestId !== 'string' || !/^[a-f0-9]{32}$/.test(requestId) ||
        typeof title !== 'string' || typeof titleAr !== 'string' || (!title.trim() && !titleAr.trim()) ||
        title.length > 200 || titleAr.length > 200 || !Number.isInteger(days) || days < 1 || days > 90) throw new Error('invalid_announcement');
    const ref = db.collection('publishedAnnouncements').doc(requestId);
    await db.runTransaction(async tx => {
      const existing = (await tx.get(ref)).data();
      if (existing) {
        if (existing.createdBy !== req.user.uid || existing.title !== title.trim() || existing.titleAr !== titleAr.trim() || existing.days !== days) throw new Error('invalid_announcement');
        return;
      }
      const now = new Date();
      tx.create(ref, { title: title.trim(), titleAr: titleAr.trim(), days, createdBy: req.user.uid, publishedAt: now,
        expiresAt: new Date(now.getTime() + days * 86400000) });
    });
    res.json({ published: true });
  }));
  router.get('/dashboard', wrap(async (req, res) => {
    const members = db.collection('members'); const now = new Date();
    const queries = [members, members.where('status', '==', 'active').where('expiresAt', '>', now),
      members.where('status', 'in', ['active', 'expired', 'pending_activation']).where('expiresAt', '<=', now),
      members.where('status', '==', 'pending_activation').where('expiresAt', '>', now), members.where('status', '==', 'suspended'), members.where('status', '==', 'cancelled'),
      members.where('status', '==', 'expired').where('expiresAt', '>', now)];
    const counts = await Promise.all(queries.map(async (query) => (await query.count().get()).data().count));
    const [recent, expiring] = await Promise.all([
      members.orderBy('createdAt', 'desc').limit(6).get(),
      members.where('status', '==', 'active').where('expiresAt', '>', now)
        .where('expiresAt', '<=', new Date(now.getTime() + 7 * 86400000)).orderBy('expiresAt').limit(10).get(),
    ]);
    res.json({ total: counts[0], active: counts[1], expired: counts[2] + counts[6], pending: counts[3], suspended: counts[4], cancelled: counts[5],
      recent: recent.docs.map((doc) => safeMember(doc.id, doc.data())), expiring: expiring.docs.map((doc) => safeMember(doc.id, doc.data())) });
  }));
  router.get('/members', wrap(async (req, res) => {
    const q = String(req.query.q || '').trim().toLowerCase().slice(0, 100);
    const field = ['fullName', 'email', 'membershipNumber'].includes(req.query.field) ? req.query.field : 'fullName';
    const status = String(req.query.status || '');
    let query = db.collection('members').orderBy(FieldPath.documentId());
    if (req.query.cursor) {
      if (!/^[A-Z0-9-]{1,30}$/.test(req.query.cursor)) throw new Error('invalid_cursor');
      query = query.startAfter(req.query.cursor);
    }
    // Bounded scan preserves compatibility with legacy records lacking search
    // indexes. Pagination resumes at the last examined document, not last match.
    const snapshot = await query.limit(200).get(); const members = []; let examined = 0; let cursor = null;
    for (const doc of snapshot.docs) {
      examined++; cursor = doc.id; const data = doc.data();
      if ((!status || effectiveStatus(data) === status) && (!q || String(data[field] || (field === 'membershipNumber' ? doc.id : '')).toLowerCase().includes(q))) {
        members.push(safeMember(doc.id, data));
      }
      if (members.length === 50) break;
    }
    res.json({ members, nextCursor: examined < snapshot.size || snapshot.size === 200 ? cursor : null });
  }));
  function memberRef(id) {
    if (!/^[A-Z0-9-]{1,30}$/.test(id)) throw new Error('invalid_member');
    return db.collection('members').doc(id);
  }
  router.post('/members/:id/renew', wrap(async (req, res) => {
    memberRef(req.params.id);
    res.json(await renewMembership({ db, id: req.params.id, days: req.body?.days,
      requestId: req.body?.requestId, planId: req.body?.planId, actor: req.user.uid }));
  }));
  router.get('/members/:id/renewals', wrap(async (req, res) => {
    const ref = memberRef(req.params.id);
    let query = ref.collection('renewals').orderBy(FieldPath.documentId()).limit(50);
    if (req.query.cursor) {
      if (!/^[a-f0-9]{32}$/.test(req.query.cursor)) throw new Error('invalid_cursor');
      query = query.startAfter(req.query.cursor);
    }
    const page = await query.get();
    res.json({ renewals: page.docs.map(doc => {
      const data = doc.data();
      return { id: doc.id, days: data.days, planName: data.planName || '',
        previousExpiresAt: dateOf(data.previousExpiresAt)?.toISOString() || null,
        expiresAt: dateOf(data.expiresAt)?.toISOString() || null,
        createdAt: dateOf(data.createdAt)?.toISOString() || null };
    }), nextCursor: page.size === 50 ? page.docs.at(-1).id : null });
  }));
  router.post('/members/:id/status', wrap(async (req, res) => {
    const ref = memberRef(req.params.id); const status = req.body?.status;
    if (!['active', 'suspended', 'cancelled'].includes(status)) throw new Error('invalid_status');
    await db.runTransaction(async (tx) => {
      const member = await tx.get(ref); if (!member.exists || member.data().status === 'deleting') throw new Error('invalid_member');
      tx.update(ref, { status: status === 'active' ? membershipState({ ...member.data(), status: 'active' }).status : status, updatedAt: new Date() });
      tx.create(ref.collection('audit').doc(), { action: 'status_changed', status, createdBy: req.user.uid, createdAt: new Date() });
    });
    res.json({ updated: true });
  }));
  router.post('/members/:id/reset-code', wrap(async (req, res) => {
    const ref = memberRef(req.params.id); const generated = newCode();
    generated.secret.activationCodeExpiresAt = new Date(Date.now() + 3600000);
    await db.runTransaction(async (tx) => {
      const member = await tx.get(ref); const uid = member.data()?.uid;
      if (!uid || member.data().status === 'deleting') throw new Error('invalid_member');
      const profile = await tx.get(db.collection('users').doc(uid));
      if (profile.exists && (profile.data().role !== 'member' || (profile.data().memberId && profile.data().memberId !== ref.id))) throw new Error('invalid_member');
      tx.set(db.collection('memberPasswordResets').doc(ref.id), { ...generated.secret, uid });
      tx.create(ref.collection('audit').doc(), { action: 'reset_code_issued', createdBy: req.user.uid, createdAt: new Date() });
      tx.create(db.collection('users').doc(uid).collection('notifications').doc(), { kind: 'reset_code_issued', createdAt: new Date() });
    });
    res.json({ membershipNumber: ref.id, activationCode: generated.activationCode,
      activationCodeExpiresAt: generated.secret.activationCodeExpiresAt.toISOString() });
  }));
  return router;
}
module.exports = createAdminToolsRouter;
