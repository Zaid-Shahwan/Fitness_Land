const express = require('express');
const { isDeepStrictEqual } = require('node:util');
const { createVerifiedMiddleware } = require('../services/access');
const { activeMember } = require('../middleware/active-member');
const { gymDate } = require('../services/member-home');
const { exercises, planTitlesAr } = require('../services/workout-library');
const { dateOf } = require('../services/activation');

const dayMs = 86400000;
const fields = ['weightKg', 'waistCm', 'chestCm', 'hipsCm', 'armCm', 'thighCm'];
function invalid() { throw Object.assign(new Error('invalid_progress'), { status: 400 }); }
function validDate(value, today) {
  if (typeof value !== 'string' || !/^\d{4}-\d{2}-\d{2}$/.test(value) || value > today) invalid();
  const date = new Date(value + 'T00:00:00Z');
  if (!Number.isFinite(date.getTime()) || date.toISOString().slice(0, 10) !== value) invalid();
  return date;
}
function measurementValues(input) {
  if (!input || typeof input !== 'object' || Array.isArray(input)) invalid();
  const entries = Object.entries(input);
  if (!entries.length || entries.some(([key, n]) => !fields.includes(key) ||
      !Number.isFinite(n) || n <= 0 || n > 1000)) invalid();
  return Object.fromEntries(entries);
}
async function saveVersion(db, ref, version, data) {
  if (!Number.isSafeInteger(version) || version < 0) invalid();
  return db.runTransaction(async tx => {
    const current = (await tx.get(ref)).data();
    const latest = current?.version || 0;
    if (latest !== version) {
      if (latest === version + 1 && isDeepStrictEqual(current.data, data)) return { version: latest };
      throw Object.assign(new Error('progress_changed'), { status: 409 });
    }
    tx.set(ref, { data, version: latest + 1 });
    return { version: latest + 1 };
  });
}
function summarizeSession(item) {
  const performance = {};
  for (const ex of exercises) {
    const sets = item.logs?.[ex.id];
    if (!Array.isArray(sets)) continue;
    const valid = sets.filter(s => Number.isInteger(s?.reps) && s.reps > 0 && Number.isFinite(s.weightKg) && s.weightKg >= 0);
    if (valid.length) performance[ex.id] = {
      maxKg: Math.max(...valid.map(s => s.weightKg)),
      reps: valid.reduce((count, set) => count + set.reps, 0),
    };
  }
  const completed = dateOf(item.completedAt);
  return { date: item.date || (completed && gymDate.format(completed)), title: item.title,
    titleAr: Object.hasOwn(planTitlesAr, item.plan) ? planTitlesAr[item.plan] : item.title, performance };
}
function createProgressRouter({ db, auth }) {
  const router = express.Router();
  router.use(createVerifiedMiddleware(auth), activeMember(db));
  const handle = action => async (req, res) => {
    try { res.json(await action(req)); }
    catch (err) {
      if ([400, 409].includes(err.status)) return res.status(err.status).json({ error: err.message });
      res.status(503).json({ error: 'service_unavailable' });
    }
  };
  router.get('/', handle(async req => {
    const today = gymDate.format(new Date());
    const end = req.query.end || today;
    const until = validDate(end, today);
    const start = req.query.start || new Date(until.getTime() - 29 * dayMs).toISOString().slice(0, 10);
    const from = validDate(start, today);
    if (from > until || until - from > 365 * dayMs) invalid();
    const owner = req.owner;
    const [measurements, workouts, goal] = await Promise.all([
      owner.collection('measurements').orderBy('__name__').startAt(start).endAt(end).get(),
      // Include UTC boundary days, then filter by the recorded gym date.
      owner.collection('workoutSessions').where('completedAt', '>=', new Date(from.getTime() - dayMs))
        .where('completedAt', '<', new Date(until.getTime() + 2 * dayMs)).orderBy('completedAt').get(),
      owner.collection('progressSettings').doc('goals').get(),
    ]);
    return { today, start, end, measurements: measurements.docs.map(doc => ({ date: doc.id, ...doc.data() })),
      sessions: workouts.docs.map(doc => summarizeSession(doc.data())).filter(s => s.date >= start && s.date <= end),
      goals: goal.data() || { version: 0, data: [] }, exercises: exercises.map(({ id, name, nameAr }) => ({ id, name, nameAr })) };
  }));
  router.post('/measurement', handle(req => {
    const { date, values, version } = req.body || {};
    validDate(date, gymDate.format(new Date()));
    return saveVersion(db, req.owner.collection('measurements').doc(date), version, measurementValues(values));
  }));
  router.post('/goals', handle(req => {
    const { goals, version } = req.body || {};
    if (!Array.isArray(goals) || goals.length > 12 ||
        goals.some(g => typeof g !== 'string' || !g.trim() || g.trim().length > 200)) invalid();
    return saveVersion(db, req.owner.collection('progressSettings').doc('goals'), version, goals.map(g => g.trim()));
  }));
  return router;
}
module.exports = { createProgressRouter, measurementValues, saveVersion, summarizeSession, validDate };
