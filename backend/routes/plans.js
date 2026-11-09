const express = require('express');
function validatePlan(input) {
  const name = typeof input?.name === 'string' ? input.name.trim() : '';
  if (name.length < 2 || name.length > 100 || !Number.isInteger(input.durationDays) ||
      input.durationDays < 1 || input.durationDays > 366 || typeof input.active !== 'boolean') throw new Error('invalid_plan');
  return { name, durationDays: input.durationDays, active: input.active };
}
function createPlansRouter({ db, requireAdmin }) {
  const router = express.Router();
  router.use(requireAdmin);
  router.use((req, res, next) => { res.set('Cache-Control', 'no-store'); next(); });
  router.get('/', async (req, res) => {
    try {
      const page = await db.collection('membershipPlans').orderBy('__name__').limit(100).get();
      res.json({ plans: page.docs.map(doc => ({ id: doc.id, ...validatePlan(doc.data()) })) });
    } catch (_) { res.status(503).json({ error: 'service_unavailable' }); }
  });
  router.put('/:id', async (req, res) => {
    try {
      if (!/^[A-Za-z0-9_-]{1,60}$/.test(req.params.id)) throw new Error('invalid_plan');
      const plan = validatePlan(req.body);
      await db.runTransaction(async tx => {
        const ref = db.collection('membershipPlans').doc(req.params.id);
        const existing = await tx.get(ref);
        // Bounded catalog avoids silently hiding plans beyond the listing limit.
        const catalog = await tx.get(db.collection('membershipPlans').limit(100));
        if (!existing.exists && catalog.size >= 100) throw new Error('invalid_plan_limit');
        const now = new Date();
        tx.set(ref, { ...plan, createdAt: existing.data()?.createdAt || now, updatedAt: now });
        tx.create(db.collection('adminAudit').doc(), { action: 'plan_saved', planId: ref.id, ...plan, createdAt: now, createdBy: req.user.uid });
      });
      res.json({ saved: true });
    } catch (error) {
      const invalid = error.message.startsWith('invalid_');
      res.status(invalid ? 400 : 503).json({ error: invalid ? error.message : 'service_unavailable' });
    }
  });
  return router;
}
module.exports = { createPlansRouter, validatePlan };
