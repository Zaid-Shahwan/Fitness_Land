const { normalizeRows, emailKey, fingerprint, memberFields } = require('./member-import-data');
const { dateOf } = require('./activation');

async function createPreview({ db, auth, uid, uploadId, sheetName, mapping }) {
  if (!/^[a-f0-9-]{36}$/.test(uploadId ?? '')) throw new Error('invalid_upload');
  const upload = (await db.collection('importUploads').doc(uploadId).get()).data();
  if (!upload || upload.createdBy !== uid || (dateOf(upload.expiresAt)?.getTime() ?? 0) <= Date.now()) throw new Error('upload_expired');
  const sheet = JSON.parse(upload.sheetsJSON).find((sheet) => sheet.name === sheetName);
  if (!sheet) throw new Error('invalid_sheet');
  const rows = normalizeRows(sheet.rows, mapping, sheet.headerRow || 1);
  if (!rows.length) throw new Error('invalid_file');
  for (let offset = 0; offset < rows.length; offset += 5) {
    await Promise.all(rows.slice(offset, offset + 5).map(async (row) => {
      if (row.errors.length) { row.action = 'invalid'; return; }
      const [member, duplicates] = await Promise.all([
        db.collection('members').doc(row.data.membershipNumber).get(),
        row.data.email ? db.collection('members').where('email', '==', row.data.email).limit(2).get() : Promise.resolve({ docs: [] }),
      ]);
      if (duplicates.docs.some((doc) => doc.id !== row.data.membershipNumber)) row.errors.push('email_exists');
      if (member.exists) {
        if (row.data.email && member.data().email !== row.data.email) row.errors.push('email_change_blocked');
        row.expected = fingerprint(member.data()); row.action = 'existing';
      } else {
        try { if (row.data.email) { await auth.getUserByEmail(row.data.email); row.errors.push('auth_account_exists'); } }
        catch (error) { if (error.code !== 'auth/user-not-found') throw error; }
        row.action = 'create';
      }
      if (row.errors.length) row.action = 'invalid';
    }));
  }
  const counts = { total: rows.length, create: 0, existing: 0, invalid: 0 };
  const errors = {};
  for (const row of rows) { counts[row.action]++; for (const error of row.errors) errors[error] = (errors[error] || 0) + 1; }
  const rowsJSON = JSON.stringify(rows);
  if (Buffer.byteLength(rowsJSON) > 750000) throw new Error('file_too_complex');
  const ref = db.collection('memberImports').doc();
  await ref.create({ createdBy: uid, createdAt: new Date(), expiresAt: new Date(Date.now() + 30 * 60000),
    fileName: upload.fileName, counts, errors, rowsJSON, status: 'preview', next: 0,
    resultCounts: { imported: 0, updated: 0, skipped: 0, invalid: 0, failed: 0 } });
  return { importId: ref.id, counts, errors, rows: rows.map(({ expected, ...row }) => row) };
}

async function commitRow({ db, jobRef, row, index, uid, updateExisting }) {
  const resultRef = jobRef.collection('rows').doc(String(index).padStart(5, '0'));
  return db.runTransaction(async (tx) => {
    const [previous, jobSnap] = await Promise.all([tx.get(resultRef), tx.get(jobRef)]);
    if (previous.exists) return { ...previous.data(), replayed: true };
    const job = jobSnap.data();
    if (!job || job.createdBy !== uid || job.status !== 'running' || job.updateExisting !== updateExisting) throw new Error('invalid_import');
    if ((dateOf(job.expiresAt)?.getTime() ?? 0) <= Date.now()) throw new Error('preview_expired');
    let outcome = { row: row.row, membershipNumber: row.data.membershipNumber, email: row.data.email, result: 'invalid', errors: row.errors };
    if (!row.errors.length) {
      const memberRef = db.collection('members').doc(row.data.membershipNumber);
      const emailRef = db.collection('memberEmails').doc(emailKey(row.data.email));
      const secretRef = db.collection('memberActivations').doc(memberRef.id);
      const [member, emailIndex, duplicates, secret] = await Promise.all([
        tx.get(memberRef), row.data.email ? tx.get(emailRef) : Promise.resolve({ exists: false }), row.data.email ? tx.get(db.collection('members').where('email', '==', row.data.email).limit(2)) : Promise.resolve({ docs: [] }), tx.get(secretRef),
      ]);
      const emailConflict = (emailIndex.exists && emailIndex.data().memberId !== memberRef.id) || duplicates.docs.some((doc) => doc.id !== memberRef.id);
      if (emailConflict) outcome = { ...outcome, result: 'failed', errors: ['email_exists'] };
      else if (row.action === 'existing' && !updateExisting) outcome = { ...outcome, result: 'skipped', errors: [] };
      else if (member.exists) {
        if (member.data().status === 'deleting' || row.action !== 'existing' || fingerprint(member.data()) !== row.expected || (row.data.email && member.data().email !== row.data.email)) {
          outcome = { ...outcome, result: 'failed', errors: ['member_changed'] };
        } else {
          const old = member.data();
          // Imports never alter UID, account activation, or passwords.
          const update = memberFields(row.data);
          if (!row.data.email) delete update.email;
          if (!row.data.planId) delete update.planId;
          else if (row.data.planId !== old.planId) update.planName = '';
          if (!row.mappedPhone) delete update.phoneNumber;
          const requested = row.data.status;
          if (requested) update.status = ['suspended', 'cancelled', 'expired'].includes(requested) ? requested : (old.uid ? 'active' : 'pending_activation');
          tx.update(memberRef, { ...update, updatedAt: new Date(), updatedBy: uid });
          if (row.data.email) tx.set(emailRef, { memberId: memberRef.id });
          outcome = { ...outcome, result: 'updated', errors: [] };
        }
      } else if (row.action === 'existing' || secret.exists) outcome = { ...outcome, result: 'failed', errors: ['member_changed'] };
      else {
        const now = new Date();
        tx.create(memberRef, { ...memberFields(row.data), status: ['suspended', 'cancelled', 'expired'].includes(row.data.status) ? row.data.status : 'pending_activation',
          createdBy: uid, createdAt: now, updatedAt: now, importId: jobRef.id });
        if (row.data.email) tx.set(emailRef, { memberId: memberRef.id });
        outcome = { ...outcome, result: 'imported', errors: [] };
      }
    }
    tx.create(resultRef, outcome);
    // Count in the same transaction as the result. Replayed requests return
    // above and cannot increment the totals again. Older jobs keep no summary.
    const summary = job.resultCounts ? {
      resultCounts: { ...job.resultCounts, [outcome.result]: (job.resultCounts[outcome.result] || 0) + 1 },
    } : {};
    tx.update(jobRef, { next: Math.max(job.next, index + 1), updatedAt: new Date(), ...summary });
    return outcome;
  });
}
async function confirmImport({ db, auth, uid, importId, updateExisting }) {
  if (!/^[A-Za-z0-9]{20}$/.test(importId ?? '') || typeof updateExisting !== 'boolean') throw new Error('invalid_import');
  const ref = db.collection('memberImports').doc(importId);
  const job = await db.runTransaction(async (tx) => {
    const snap = await tx.get(ref); const job = snap.data();
    if (!job || job.createdBy !== uid) throw new Error('invalid_import');
    if (job.status !== 'completed' && (dateOf(job.expiresAt)?.getTime() ?? 0) <= Date.now()) throw new Error('preview_expired');
    if (job.status === 'preview') tx.update(ref, { status: 'running', updateExisting, expiresAt: new Date(Date.now() + 2 * 3600000) });
    else if (job.updateExisting !== updateExisting) throw new Error('confirmation_changed');
    return job;
  });
  if (job.status === 'completed') return { complete: true, results: [], processed: job.next, total: job.counts.total };
  const rows = JSON.parse(job.rowsJSON); const results = [];
  for (let i = job.next; i < Math.min(job.next + 20, rows.length); i++) {
    let row = rows[i];
    if (row.action === 'create' && !row.errors.length && row.data.email) {
      try { await auth.getUserByEmail(row.data.email); row = { ...row, errors: ['auth_account_exists'] }; }
      catch (error) { if (error.code !== 'auth/user-not-found') throw error; }
    }
    results.push(await commitRow({ db, jobRef: ref, row, index: i, uid, updateExisting }));
  }
  const latest = (await ref.get()).data();
  const complete = latest.next >= rows.length;
  if (complete) await ref.update({ status: 'completed', completedAt: new Date() });
  return { complete, results, processed: latest.next, total: rows.length };
}
module.exports = { createPreview, confirmImport, commitRow };
