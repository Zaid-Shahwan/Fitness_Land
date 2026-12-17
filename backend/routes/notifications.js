const express = require('express');
const { createVerifiedMiddleware } = require('../services/access');
const { activeMember } = require('../middleware/active-member');
const trainer = require('../middleware/trainer');
const { createNotifications } = require('../services/notifications');

const roles = ['member', 'trainer', 'admin'];
const clientErrors = [400, 404, 409];

module.exports = function createNotificationsRouter({ db, auth, requireAdmin, role }) {
  if (!roles.includes(role)) throw new Error('invalid_notification_role');
  if (role === 'admin' && typeof requireAdmin !== 'function') throw new Error('admin_guard_required');

  const router = express.Router();
  router.use((req, res, next) => {
    res.set('Cache-Control', 'no-store');
    next();
  });

  if (role === 'member') router.use(createVerifiedMiddleware(auth), activeMember(db));
  else if (role === 'trainer') router.use(...trainer({ db, auth }));
  else router.use(requireAdmin);

  const service = createNotifications({ db });

  const preferencesFor = async uid => {
    if (role !== 'member') return null;
    const profile = (await db.collection('users').doc(uid).get()).data() || {};
    return {
      reminders: profile.reminders !== false,
      renewals: profile.renewals !== false,
      announcements: profile.announcements !== false,
    };
  };

  const handle = fn => async (req, res) => {
    try {
      res.json(await fn(req));
    } catch (error) {
      if (error && clientErrors.includes(error.status) &&
          typeof error.code === 'string' && /^[a-z_]+$/.test(error.code)) {
        return res.status(error.status).json({ error: error.code });
      }
      return res.status(503).json({ error: 'service_unavailable' });
    }
  };

  router.get('/', handle(async req => {
    const uid = req.user.uid;
    const preferences = await preferencesFor(uid);
    return service.inbox(uid, {
      role,
      category: req.query.category,
      cursor: req.query.cursor,
      preferences,
    });
  }));

  router.post('/read', handle(async req => {
    const uid = req.user.uid;
    const preferences = await preferencesFor(uid);
    return service.read(uid, {
      role,
      id: req.body?.id,
      preferences,
    });
  }));

  router.post('/read-all', handle(async req => {
    const uid = req.user.uid;
    const preferences = await preferencesFor(uid);
    return service.readAll(uid, { role, preferences });
  }));

  return router;
};
