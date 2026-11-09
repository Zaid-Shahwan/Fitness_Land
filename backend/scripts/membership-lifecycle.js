// Run from a trusted scheduler with application-default service credentials.
// Default is read-only. --apply marks expiry/eligibility; no permanent deletion.
require('dotenv').config();
const { initializeApp, applicationDefault } = require('firebase-admin/app');
const { getFirestore, FieldPath } = require('firebase-admin/firestore');
const { membershipState, reconcileMember } = require('../services/membership-lifecycle');

async function main() {
  initializeApp({ credential: applicationDefault() });
  const db = getFirestore();
  const apply = process.argv.includes('--apply');
  let cursor = null, scanned = 0, expired = 0, eligible = 0, changed = 0;
  do {
    let query = db.collection('members').orderBy(FieldPath.documentId()).limit(200);
    if (cursor) query = query.startAfter(cursor);
    const page = await query.get();
    for (const doc of page.docs) {
      const state = membershipState(doc.data());
      scanned++;
      if (state.status === 'expired') expired++;
      if (state.cleanupEligible) eligible++;
      if (apply && await reconcileMember({ db, ref: doc.ref })) changed++;
    }
    cursor = page.size === 200 ? page.docs.at(-1).id : null;
  } while (cursor);
  console.log(JSON.stringify({ mode: apply ? 'apply' : 'preview', scanned, expired, eligible, changed, deleted: 0 }));
}
main().catch(() => { console.error('Membership lifecycle job failed. Check credentials and database connectivity.'); process.exitCode = 1; });
