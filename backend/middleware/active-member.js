const { getAccess } = require('../services/access');

function activeMember(db) {
  return async (req, res, next) => {
    res.set('Cache-Control', 'no-store');
    try {
      const access = await getAccess(db, req.user);
      if (!access.allowed || access.role !== 'member') {
        return res.status(403).json({ error: 'membership_required' });
      }
      req.owner = db.collection('users').doc(req.user.uid);
      req.membership = access.member;
      return next();
    } catch (_) {
      return res.status(503).json({ error: 'service_unavailable' });
    }
  };
}
module.exports = { activeMember };
