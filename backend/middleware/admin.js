function createAdminMiddleware({ auth, db }) {
  return async function requireAdmin(req, res, next) {
    try {
      const authorization = req.headers.authorization || '';
      const [scheme, token] = authorization.split(' ');

      if (scheme !== 'Bearer' || !token) {
        return res.status(401).json({
          error: 'unauthorized',
        });
      }

      const decodedToken = await auth.verifyIdToken(token);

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
      console.error('Admin authorization failed:', error.message);

      return res.status(401).json({
        error: 'invalid_token',
      });
    }
  };
}

module.exports = createAdminMiddleware;
