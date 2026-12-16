const crypto = require('crypto');

// Shared counters work across backend instances. TTL on expiresAt can clean
// old documents; request limits do not rely on TTL deletion being immediate.
function createActivationLimiter(db) {
  return async (req, res, next) => {
    const membership = typeof req.body?.membershipNumber === 'string' ? req.body.membershipNumber.trim().toUpperCase().slice(0, 30) : '';
    const accountKey = req.user?.uid ? `uid:${req.user.uid}` : `member:${membership}`;
    const refs = [`ip:${req.ip}`, accountKey].map((key) =>
      db.collection('authRateLimits').doc(crypto.createHash('sha256').update(key).digest('hex')));
    try {
      const allowed = await db.runTransaction(async (tx) => {
        const snapshots = await Promise.all(refs.map((ref) => tx.get(ref)));
        const now = Date.now();
        const counters = snapshots.map((snapshot) => {
          const data = snapshot.data();
          return data?.expiresAt?.toMillis() > now ? data : { count: 0, expiresAt: new Date(now + 15 * 60_000) };
        });
        if (counters.some((counter, i) => counter.count >= (i === 0 ? 30 : 10))) return false;
        counters.forEach((counter, i) => tx.set(refs[i], { ...counter, count: counter.count + 1 }));
        return true;
      });
      if (!allowed) return res.set('Retry-After', '900').status(429).json({ error: 'too_many_requests' });
      return next();
    } catch (_) {
      return res.status(503).json({ error: 'service_unavailable' });
    }
  };
}
module.exports = { createActivationLimiter };
