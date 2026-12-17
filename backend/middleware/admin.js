function createAdminMiddleware({ auth, db }) {
  return async function requireAdmin(req, res, next) {
    try {
      const authorization = req.headers.authorization || '';
      const match = /^Bearer ([^\s]+)$/.exec(authorization);

      if (!match) {
        return res.status(401).json({
          error: 'unauthorized',
        });
      }

      const decodedToken = await auth.verifyIdToken(match[1], true);

      if (decodedToken.email_verified !== true) {
        return res.status(403).json({ error: 'verification_required' });
      }

      const adminDoc = await db
        .collection('users')
        .doc(decodedToken.uid)
        .get();

      if (
        !adminDoc.exists ||
        adminDoc.data()?.role !== 'admin' ||
        adminDoc.data()?.isActive !== true
      ) {
        return res.status(403).json({
          error: 'admin_access_required',
        });
      }

      req.user = decodedToken;
      return next();
    } catch (error) {
      // Never log provider error messages, which can contain account data.

      return res.status(401).json({
        error: 'invalid_token',
      });
    }
  };
}

module.exports = createAdminMiddleware;
