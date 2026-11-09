const express = require('express');
const { activateMember, loginMember, resetMemberPassword } = require('../services/activation');
const { createActivationLimiter } = require('../middleware/activation-limit');
const { createVerifiedMiddleware, getAccess } = require('../services/access');

function createAuthRouter({ db, auth }) {
  const router = express.Router();
  router.use((req, res, next) => {
    res.set('Cache-Control', 'no-store');
    next();
  });
  router.post('/activation/complete', createActivationLimiter(db), async (req, res) => {
    try {
      await activateMember({ db, auth, input: req.body });
      return res.json({ activated: true });
    } catch (error) {
      const expected = error.code === 'ACTIVATION_UNAVAILABLE' || String(error.code).startsWith('auth/');
      if (!expected) console.error('Activation service failed.');
      return res.status(expected ? 400 : 503).json({ error: expected ? 'activation_unavailable' : 'service_unavailable' });
    }
  });
  router.post('/login', createActivationLimiter(db), async (req, res) => {
    try { return res.json(await loginMember({ db, auth, input: req.body })); }
    catch (error) { return res.status(error.code === 'ACTIVATION_UNAVAILABLE' ? 401 : 503).json({ error: 'invalid_credentials' }); }
  });
  router.post('/password/reset', createActivationLimiter(db), async (req, res) => {
    try { await resetMemberPassword({ db, input: req.body }); return res.json({ reset: true }); }
    catch (error) { return res.status(error.code === 'ACTIVATION_UNAVAILABLE' ? 400 : 503).json({ error: 'reset_unavailable' }); }
  });
  router.get('/session', createVerifiedMiddleware(auth), async (req, res) => {
    try {
      return res.json(await getAccess(db, req.user));
    } catch (_) {
      return res.status(503).json({ error: 'service_unavailable' });
    }
  });
  return router;
}
module.exports = createAuthRouter;
