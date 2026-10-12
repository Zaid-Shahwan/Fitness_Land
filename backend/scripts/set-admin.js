require('dotenv').config();

const {
  initializeApp,
  applicationDefault,
} = require('firebase-admin/app');

const { getAuth } = require('firebase-admin/auth');
const { getFirestore, FieldValue } = require('firebase-admin/firestore');

async function main() {
  const uid = process.argv[2];

  if (!uid || uid.length > 128) {
    throw new Error('Pass the admin UID as an argument.');
  }

  initializeApp({
    credential: applicationDefault(),
    projectId: process.env.FIREBASE_PROJECT_ID,
  });

  const auth = getAuth();
  const db = getFirestore();

  // Confirm that this account exists in Firebase Authentication.
  const user = await auth.getUser(uid);

  // Grant admin access through a trusted local script.
  await db.collection('users').doc(user.uid).set(
    {
      role: 'admin',
      isActive: true,
      updatedAt: FieldValue.serverTimestamp(),
    },
    { merge: true }
  );

  console.log('Admin role assigned successfully.');
}

main().catch((error) => {
  console.error('Could not assign admin role:', error.message);
  process.exitCode = 1;
});