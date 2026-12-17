const express = require('express');
const cors = require('cors');
const createMembersRouter = require('./routes/members');
const createImportRouter = require('./routes/imports');
const createAdminToolsRouter = require('./routes/admin-tools');
const { createPlansRouter } = require('./routes/plans');
const { initializeApp, applicationDefault } = require('firebase-admin/app');
const { getFirestore } = require('firebase-admin/firestore');
const { getAuth } = require('firebase-admin/auth');
const createAuthRouter = require('./routes/auth');
const { createWorkoutsRouter } = require('./routes/workouts');
const { createProgressRouter } = require('./routes/progress');
const { createMemberAccountRouter } = require('./routes/member-account');
const createAdminMiddleware = require('./middleware/admin');
const { createAdminTrainersRouter, createTrainerRouter } = require('./routes/trainers');
const createNotificationsRouter = require('./routes/notifications');
require('dotenv').config();

const app = express();
const PORT = process.env.PORT || 3000;
const proxies = (process.env.TRUSTED_PROXY_CIDRS || '').split(',').map(value => value.trim()).filter(Boolean);
if (proxies.length) app.set('trust proxy', proxies);

const origins = new Set((process.env.WEB_ORIGINS || '').split(',').map(value => value.trim()).filter(Boolean));
app.use(cors({ origin(origin, callback) {
  const local = process.env.NODE_ENV !== 'production' && /^http:\/\/(localhost|127\.0\.0\.1)(:\d+)?$/.test(origin || '');
  callback(null, !origin || origins.has(origin) || local);
} }));
app.disable('x-powered-by');
app.use((req, res, next) => {
  const started = Date.now();
  res.on('finish', () => {
    if (res.statusCode >= 500) console.error(JSON.stringify({
      event: 'request_failed', method: req.method, route: req.route?.path || 'request',
      status: res.statusCode, durationMs: Date.now() - started,
    }));
  });
  next();
});
app.use('/trainer/training', express.json({ limit: '256kb' }));
app.use(express.json({ limit: '16kb' }));

// Initialize Firebase Admin using the credentials path in .env.
initializeApp({
  credential: applicationDefault(),
});

const db = getFirestore();

const auth = getAuth();
app.use('/trainer/training', require('./routes/training')({ db, auth, messaging: process.env.FIRESTORE_EMULATOR_HOST ? null : require('firebase-admin/messaging').getMessaging() }));
app.use('/trainer/notifications', createNotificationsRouter({ db, auth, role: 'trainer' }));
app.use('/admin/trainers', createAdminTrainersRouter({ db, auth }));
app.use('/trainer', createTrainerRouter({ db, auth }));
app.use('/auth/workout-notifications', require('./routes/workout-notifications')({db,auth}));
app.use('/auth/training-progress', require('./routes/training-progress')({db,auth}));
app.use('/auth/training-sessions', require('./routes/training-sessions')({db,auth}));
app.use('/auth/workouts', createWorkoutsRouter({ db, auth }));
app.use('/auth/progress', createProgressRouter({ db, auth }));
app.use('/auth/account', createMemberAccountRouter({ db, auth }));
app.use('/auth/notifications', createNotificationsRouter({ db, auth, role: 'member' }));

const requireAdmin = createAdminMiddleware({
  auth,
  db,
});

app.use('/admin/notifications', createNotificationsRouter({ db, requireAdmin, role: 'admin' }));
app.use('/admin/members/import', createImportRouter({ db, auth, requireAdmin }));
app.use('/admin', createAdminToolsRouter({ db, requireAdmin }));
app.use('/admin/plans', createPlansRouter({ db, requireAdmin }));

app.use(
  '/admin/members',
  createMembersRouter({
    db,
    auth,
    requireAdmin,
  })
);

app.use(
  '/auth',
  createAuthRouter({
    db,
    auth,
  })
);

app.get('/health', (req, res) => {
  res.json({
    status: 'ok',
    service: 'Fitness Land API',
  });
});

app.get('/firebase-health', requireAdmin, async (req, res) => {
  try {
    await db.collection('_health_checks').limit(1).get();

    res.json({
      status: 'ok',
      firebase: 'connected',
    });
  } catch (error) {
    console.error('Firebase health check failed:', error.message);

    res.status(500).json({
      status: 'error',
      firebase: 'connection failed',
    });
  }
});

// Keep parser and unexpected errors free of request contents and stack traces.
app.use((error, req, res, next) => {
  if (res.headersSent) return next(error);
  const status = error.type === 'entity.too.large' ? 413 : 400;
  return res.status(status).json({ error: 'invalid_request' });
});

if (require.main === module) {
  app.listen(PORT, '0.0.0.0', () => {
    console.log(`Fitness Land API is running on port ${PORT}`);
  });
}
module.exports = app;
