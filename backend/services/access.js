const { dateOf } = require('./activation');
const { membershipState } = require('./membership-lifecycle');
function createVerifiedMiddleware(auth) {
  return async (req, res, next) => {
    const match = /^Bearer ([^\s]+)$/.exec(req.headers.authorization || '');
    if (!match) return res.status(401).json({ error: 'unauthorized' });
    try {
      const token = await auth.verifyIdToken(match[1], true);
      req.user = token;
      return next();
    } catch (_) {
      return res.status(401).json({ error: 'unauthorized' });
    }
  };
}
async function getAccess(db, token) {
  const profile = (await db.collection('users').doc(token.uid).get()).data();
  if (!profile || profile.isActive !== true) return { allowed: false };
  if (profile.role === 'admin') return { allowed: token.email_verified === true, role: 'admin', requiresVerification: token.email_verified !== true };
  if (profile.role === 'trainer') {
    if (profile.setupComplete !== true) await require('./trainers').completeTrainerSetup(db, token);
    return {
      allowed: token.email_verified === true && profile.managementPending !== true,
      role: 'trainer', requiresVerification: token.email_verified !== true,
    };
  }
  if (profile.role !== 'member' || typeof profile.memberId !== 'string' ||
      !/^[A-Z0-9-]{1,30}$/.test(profile.memberId)) return { allowed: false };
  const member = (await db.collection('members').doc(profile.memberId).get()).data();
  if (!member || member.uid !== token.uid || typeof profile.credentialVersion !== 'string' || profile.credentialVersion !== token.credentialVersion ||
      member.status === 'deleting') return { allowed: false };
  const state = membershipState(member);
  // Explicit allowlist: activation secrets and internal fields never leave here.
  return { allowed: state.accessAllowed, role: 'member', member: {
    membershipNumber: member.membershipNumber || profile.memberId, fullName: member.fullName,
    preferredName: profile.preferredName || '', privateGreeting: profile.privateGreeting === true,
    planId: member.planId, planName: member.planName || '', status: state.status,
    startsAt: state.startsAt, expiresAt: state.expiresAt, expirationDate: member.expirationDate || null,
    startDate: member.startDate || null, remainingDays: state.remainingDays, notStarted: state.notStarted,
    cleanupEligibleAt: state.cleanupEligibleAt, activated: true,
    createdAt: dateOf(member.createdAt)?.toISOString() || null,
    updatedAt: dateOf(member.updatedAt)?.toISOString() || null,
  } };
}
module.exports = { createVerifiedMiddleware, getAccess };
