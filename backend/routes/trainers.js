const express = require('express');
const { FieldPath } = require('firebase-admin/firestore');
const createAdminMiddleware = require('../middleware/admin');
const createTrainerMiddleware = require('../middleware/trainer');
const { provisionTrainer, setTrainerActive, trainerRecord, publicTrainer, sendSetup, firebaseSetupSender, fail } = require('../services/trainers');
const handle = fn => async (req, res) => {
  try { res.json(await fn(req)); }
  catch (error) { res.status(error.status || 503).json({ error: error.status ? error.code : 'service_unavailable' }); }
};
function createAdminTrainersRouter({ db, auth, sendEmail = firebaseSetupSender() }) {
  const router = express.Router();
  router.use((req,res,next) => { res.set('Cache-Control','no-store'); next(); });
  router.use(createAdminMiddleware({ db, auth }));
  router.get('/', handle(async req => {
    const q = String(req.query.q || '').trim().toLowerCase();
    const cursor = req.query.cursor;
    if (q.length > 100 || (cursor && !/^[A-Za-z0-9_-]{1,128}$/.test(cursor))) throw fail('invalid_trainer', 400);
    // Bounded scan with cursor: search can return an empty page with more pages available.
    let query = db.collection('users').where('role', '==', 'trainer').orderBy(FieldPath.documentId()).limit(50);
    if (cursor) query = query.startAfter(cursor);
    const snapshot = await query.get();
    const matching = snapshot.docs.filter(d => !q || `${d.data().displayName} ${d.data().email}`.toLowerCase().includes(q));
    const trainers = await Promise.all(matching.map(async d => publicTrainer(d.id, d.data(), await auth.getUser(d.id))));
    return { trainers, nextCursor: snapshot.docs.length === 50 ? snapshot.docs.at(-1).id : null };
  }));
  router.post('/', handle(async req => ({ trainer: await provisionTrainer({ db, auth, input: req.body, adminUid: req.user.uid }) })));
  router.get('/:uid', handle(async req => {
    const { profile } = await trainerRecord(db, req.params.uid);
    return { trainer: publicTrainer(req.params.uid, profile, await auth.getUser(req.params.uid)) };
  }));
  router.post('/:uid/active', handle(async req => {
    if (Object.keys(req.body || {}).some(k => k !== 'active')) throw fail('invalid_trainer', 400);
    return { trainer: await setTrainerActive({ db, auth, uid: req.params.uid, active: req.body?.active, adminUid: req.user.uid }) };
  }));
  router.post('/:uid/setup-email', handle(async req => sendSetup({ db, auth, uid: req.params.uid, sendEmail, locale: req.body?.locale })));
  return router;
}
function createTrainerRouter({ db, auth }) {
  const router = express.Router();
  router.use((req,res,next) => { res.set('Cache-Control','no-store'); next(); });
  router.use(...createTrainerMiddleware({ db, auth }));
  router.get('/profile', handle(async req => ({ trainer: publicTrainer(req.user.uid, req.trainerProfile, req.trainerAuth) })));
  return router;
}
module.exports = { createAdminTrainersRouter, createTrainerRouter };
