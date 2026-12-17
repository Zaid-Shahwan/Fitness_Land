const { createVerifiedMiddleware } = require('../services/access');
const { completeTrainerSetup } = require('../services/trainers');
function createTrainerMiddleware({ db, auth }) {
  const verify = createVerifiedMiddleware(auth);
  return [verify, async (req, res, next) => {
    try {
      const profile = (await db.collection('users').doc(req.user.uid).get()).data();
      if (profile?.role !== 'trainer' || profile.isActive !== true || profile.managementPending) return res.status(403).json({ error: 'trainer_access_required' });
      const user = await auth.getUser(req.user.uid);
      if (user.disabled) return res.status(403).json({ error: 'trainer_access_required' });
      if (req.user.email_verified !== true || user.emailVerified !== true) return res.status(403).json({ error: 'verification_required' });
      if (profile.setupComplete !== true) {
        await completeTrainerSetup(db, req.user);
        profile.setupComplete = req.user.firebase?.sign_in_provider === 'password';
      }
      req.trainerProfile = profile; req.trainerAuth = user;
      next();
    } catch (_) { res.status(503).json({ error: 'service_unavailable' }); }
  }];
}
module.exports = createTrainerMiddleware;
