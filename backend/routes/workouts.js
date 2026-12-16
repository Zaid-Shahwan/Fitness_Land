const express = require('express');
const { isDeepStrictEqual } = require('node:util');
const { exercises, plans } = require('../services/workout-library');
const { gymDate } = require('../services/member-home');
const { createVerifiedMiddleware } = require('../services/access');
const { activeMember } = require('../middleware/active-member');
const { dateOf } = require('../services/activation');

const names = { beginner: 'Beginner workout', intermediate: 'Intermediate workout', advanced: 'Advanced workout' };
function reject(status, code) { throw Object.assign(new Error(code), { status }); }
function selectPlan(input) {
  const key = input?.plan;
  if (typeof key !== 'string') reject(400, 'invalid_plan');
  if (Object.hasOwn(plans, key)) return { plan: key, title: names[key], exerciseIds: plans[key] };
  const ids = input.exerciseIds;
  const title = typeof input.title === 'string' ? input.title.trim() : '';
  if (key !== 'custom' || !title || title.length > 80 || !Array.isArray(ids) ||
      ids.length < 1 || ids.length > exercises.length || new Set(ids).size !== ids.length ||
      !ids.every(id => exercises.some(ex => ex.id === id))) reject(400, 'invalid_plan');
  return { plan: key, title, exerciseIds: ids };
}
function validateSets(sets) {
  if (!Array.isArray(sets) || sets.length < 1 || sets.length > 20) reject(400, 'invalid_sets');
  return sets.map(set => {
    if (!Number.isInteger(set?.reps) || set.reps < 1 || set.reps > 1000 ||
        !Number.isFinite(set.weightKg) || set.weightKg < 0 || set.weightKg > 1000) reject(400, 'invalid_sets');
    return { reps: set.reps, weightKg: set.weightKg };
  });
}

function recordExercise(day, id, sets) {
  if (!day?.exerciseIds?.includes(id)) reject(409, 'day_changed');
  const logs = day.logs || {};
  if (logs[id]) {
    if (!isDeepStrictEqual(logs[id], sets)) reject(409, 'exercise_already_saved');
    return null;
  }
  const next = { ...logs, [id]: sets };
  return { logs: next, completedExercises: Object.keys(next).length };
}

function createWorkoutsRouter({ db, auth }) {
  const router = express.Router();
  router.use(createVerifiedMiddleware(auth));
  router.use(activeMember(db));
  const endpoint = handler => async (req, res) => {
    try { res.json(await handler(req)); }
    catch (err) {
      if ([400, 403, 404, 409].includes(err.status)) return res.status(err.status).json({ error: err.message });
      res.status(503).json({ error: 'service_unavailable' });
    }
  };
  const assignments = require('../services/training/assignments').createAssignments({db});
  router.get('/assigned', endpoint(req => assignments.read(req.user.uid, req.query.id)));
  router.get('/', endpoint(async req => {
    const date = gymDate.format(new Date());
    const [today, custom, assigned] = await Promise.all([
      req.owner.collection('workoutDays').doc(date).get(),
      req.owner.collection('workoutPreferences').doc('custom').get(),
      assignments.read(req.user.uid),
    ]);
    return { assignedProgram: assigned.program, date, exercises, plans, today: today.data() ?? null, custom: custom.data() ?? null };
  }));
  router.post('/start', endpoint(async req => {
    const selection = selectPlan(req.body);
    const date = gymDate.format(new Date());
    if (req.body.date !== date) reject(409, 'day_changed');
    const ref = req.owner.collection('workoutDays').doc(date);
    await db.runTransaction(async tx => {
      const existing = (await tx.get(ref)).data();
      if (existing) {
        if (existing.plan === selection.plan && existing.title === selection.title && isDeepStrictEqual(existing.exerciseIds, selection.exerciseIds)) return;
        reject(409, 'day_changed');
      }
      tx.create(ref, { ...selection, totalExercises: selection.exerciseIds.length, completedExercises: 0, logs: {} });
      if (selection.plan === 'custom') tx.set(req.owner.collection('workoutPreferences').doc('custom'), selection);
    });
    return { date };
  }));
  router.post('/log', endpoint(async req => {
    const { date, exerciseId } = req.body || {};
    if (date !== gymDate.format(new Date())) reject(409, 'day_changed');
    const sets = validateSets(req.body.sets);
    const ref = req.owner.collection('workoutDays').doc(date);
    await db.runTransaction(async tx => {
      const day = (await tx.get(ref)).data();
      const update = recordExercise(day, exerciseId, sets);
      if (!update) return;
      tx.update(ref, update);
      if (update.completedExercises === day.exerciseIds.length) {
        tx.create(req.owner.collection('workoutSessions').doc(date), {
          title: day.title, plan: day.plan, date, exerciseIds: day.exerciseIds, logs: update.logs, completedAt: new Date(),
        });
      }
    });
    return { saved: true };
  }));
  router.get('/history', endpoint(async req => {
    const sessions = req.owner.collection('workoutSessions');
    let query = sessions.orderBy('completedAt', 'desc').limit(21);
    if (req.query.cursor) {
      if (!/^[a-zA-Z0-9_-]{1,128}$/.test(req.query.cursor)) reject(400, 'invalid_cursor');
      const cursor = await sessions.doc(req.query.cursor).get();
      if (!cursor.exists) reject(400, 'invalid_cursor');
      query = query.startAfter(cursor);
    }
    const page = await query.get();
    const items = page.docs.slice(0, 20).map(doc => {
      const item = doc.data();
      return { title: item.title, plan: item.plan || '', date: item.date || dateOf(item.completedAt)?.toISOString().slice(0, 10), logs: item.logs || {} };
    });
    return { items, cursor: page.size > 20 ? page.docs[19].id : null };
  }));
  return router;
}
module.exports = { createWorkoutsRouter, selectPlan, validateSets, recordExercise };
