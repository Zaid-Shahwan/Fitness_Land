const { dateOf } = require('./activation');
const DAY = 86400000;

// UTC calendar arithmetic clamps month-end dates (Nov 30 -> Feb 28/29).
function addCalendarMonths(date, months) {
  const result = new Date(date);
  const day = result.getUTCDate();
  result.setUTCDate(1);
  result.setUTCMonth(result.getUTCMonth() + months);
  const last = new Date(Date.UTC(result.getUTCFullYear(), result.getUTCMonth() + 1, 0)).getUTCDate();
  result.setUTCDate(Math.min(day, last));
  return result;
}

function membershipState(member, now = new Date()) {
  const expiry = dateOf(member.expiresAt);
  const start = dateOf(member.startsAt);
  let status = member.status || 'expired';
  if (!['suspended', 'cancelled', 'deleting'].includes(status)) {
    if (!expiry || expiry <= now || status === 'expired') status = 'expired';
    else if (!member.uid || status === 'pending_activation') status = 'pending_activation';
  }
  const cleanupEligibleAt = expiry ? addCalendarMonths(expiry, 3) : null;
  return {
    status,
    remainingDays: expiry && status !== 'expired' ? Math.max(0, Math.ceil((expiry - now) / DAY)) : 0,
    startsAt: start?.toISOString() ?? null,
    expiresAt: expiry?.toISOString() ?? null,
    cleanupEligibleAt: cleanupEligibleAt?.toISOString() ?? null,
    cleanupEligible: !!expiry && expiry <= now && cleanupEligibleAt <= now && status !== 'deleting',
    accessAllowed: status === 'active' && !!expiry && expiry > now && (!start || start <= now),
    notStarted: !!start && start > now,
  };
}

async function renewMembership({ db, id, days, requestId, planId, actor, now = new Date() }) {
  if (!Number.isInteger(days) || days < 1 || days > 366 || !/^[a-f0-9]{32}$/.test(requestId || '') ||
      (planId !== undefined && !/^[A-Za-z0-9_-]{1,60}$/.test(planId))) throw new Error('invalid_renewal');
  const ref = db.collection('members').doc(id);
  return db.runTransaction(async tx => {
    const history = ref.collection('renewals').doc(requestId);
    const [member, previous] = await Promise.all([tx.get(ref), tx.get(history)]);
    if (previous.exists) {
      const saved = previous.data();
      if (saved.days !== days || (saved.selectedPlanId || null) !== (planId || null) || saved.createdBy !== actor) throw new Error('invalid_renewal_request');
      return { renewed: true, repeated: true };
    }
    if (!member.exists || member.data().status === 'deleting') throw new Error('invalid_member');
    const plan = planId ? (await tx.get(db.collection('membershipPlans').doc(planId))).data() : null;
    if (planId && (!plan || plan.active !== true || plan.durationDays !== days)) throw new Error('invalid_plan');
    const data = member.data();
    const oldExpiry = dateOf(data.expiresAt);
    const base = new Date(Math.max(oldExpiry?.getTime() || 0, now.getTime()));
    const expiresAt = new Date(base.getTime() + days * DAY);
    const restarts = !oldExpiry || oldExpiry <= now;
    const updates = { expiresAt, expirationDate: new Date(expiresAt - 1).toISOString().slice(0, 10),
      status: ['suspended', 'cancelled'].includes(data.status) ? data.status : (data.uid ? 'active' : 'pending_activation'),
      updatedAt: now, cleanupEligibleAt: addCalendarMonths(expiresAt, 3), cleanupEligible: false };
    if (restarts || !dateOf(data.startsAt)) {
      updates.startsAt = restarts ? now : (dateOf(data.createdAt) || now);
      updates.startDate = updates.startsAt.toISOString().slice(0, 10);
    }
    if (plan) { updates.planId = planId; updates.planName = plan.name; }
    tx.update(ref, updates);
    if (data.uid) tx.create(db.collection('users').doc(data.uid).collection('notifications').doc(requestId), {
      kind: 'renewed', days, createdAt: now,
    });
    tx.create(history, { days, selectedPlanId: planId || null, planName: plan?.name || null,
      previousExpiresAt: data.expiresAt || null, startsAt: base, expiresAt, createdAt: now, createdBy: actor });
    return { renewed: true, repeated: false };
  });
}

// Safe to schedule repeatedly: each record is reread inside its transaction.
// This job never deletes or disables an Auth account and never grants access.
async function reconcileMember({ db, ref, now = new Date() }) {
  return db.runTransaction(async tx => {
    const snapshot = await tx.get(ref);
    if (!snapshot.exists || snapshot.data().status === 'deleting') return false;
    const member = snapshot.data();
    const state = membershipState(member, now);
    const eligibleAt = state.cleanupEligibleAt;
    if (member.status === state.status && member.cleanupEligible === state.cleanupEligible &&
        (dateOf(member.cleanupEligibleAt)?.toISOString() ?? null) === eligibleAt) return false;
    tx.update(ref, { status: state.status, cleanupEligible: state.cleanupEligible,
      cleanupEligibleAt: eligibleAt ? new Date(eligibleAt) : null, updatedAt: now });
    tx.create(ref.collection('audit').doc(), { action: 'membership_reconciled', previousStatus: member.status || null,
      status: state.status, cleanupEligible: state.cleanupEligible, createdAt: now, createdBy: 'membership-lifecycle-job' });
    return true;
  });
}

module.exports = { addCalendarMonths, membershipState, renewMembership, reconcileMember };
