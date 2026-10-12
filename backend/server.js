const express = require('express');
const cors = require('cors');
const createMembersRouter = require('./routes/members');
const { initializeApp, applicationDefault } = require('firebase-admin/app');
const { getFirestore } = require('firebase-admin/firestore');
const { getAuth } = require('firebase-admin/auth');
const createAuthRouter = require('./routes/auth');
const createAdminMiddleware = require('./middleware/admin');
require('dotenv').config();

const app = express();
const PORT = process.env.PORT || 3000;

app.use(cors());
app.use(express.json());

// Initialize Firebase Admin using the credentials path in .env.
initializeApp({
  credential: applicationDefault(),
});

const db = getFirestore();

const auth = getAuth();

const requireAdmin = createAdminMiddleware({
  auth,
  db,
});

app.use(
  '/admin/members',
  createMembersRouter({
    db,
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

app.get('/firebase-health', async (req, res) => {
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

app.listen(PORT, '0.0.0.0', () => {
  console.log(`Fitness Land API is running on port ${PORT}`);
});