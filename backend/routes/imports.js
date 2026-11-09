const express = require('express');
const crypto = require('node:crypto');
const { adaptGymExport } = require('../services/gym-export');
const { parseUpload } = require('../services/spreadsheet');
const { createPreview, confirmImport } = require('../services/member-import');
function createImportRouter({ db, auth, requireAdmin }) {
  const router = express.Router();
  router.use(requireAdmin);
  router.use((req, res, next) => { res.set('Cache-Control', 'no-store'); next(); });
  router.post('/upload', express.raw({ type: 'application/octet-stream', limit: '5mb' }), async (req, res) => {
    try {
      const fileName = decodeURIComponent(req.get('X-File-Name') || '').split(/[\\/]/).pop().slice(0, 120);
      const extension = fileName.split('.').pop().toLowerCase();
      const sheets = (await parseUpload(req.body, extension)).map(adaptGymExport);
      const uploadId = crypto.randomUUID();
      await db.collection('importUploads').doc(uploadId).create({ fileName, sheetsJSON: JSON.stringify(sheets),
        createdBy: req.user.uid, createdAt: new Date(), expiresAt: new Date(Date.now() + 30 * 60000) });
      return res.json({ uploadId, fileName, sheets: sheets.map((sheet) => ({ name: sheet.name,
        headers: sheet.rows[0], sample: sheet.rows.slice(1, 4), totalRows: sheet.rows.length - 1 })) });
    } catch (error) { return failure(res, error); }
  });
  router.post('/preview', async (req, res) => {
    try { return res.json(await createPreview({ db, auth, uid: req.user.uid, ...pick(req.body, ['uploadId', 'sheetName', 'mapping']) })); }
    catch (error) { return failure(res, error); }
  });
  router.post('/confirm', async (req, res) => {
    try { return res.json(await confirmImport({ db, auth, uid: req.user.uid, ...pick(req.body, ['importId', 'updateExisting']) })); }
    catch (error) { return failure(res, error); }
  });
  router.get('/history', async (req, res) => {
    try {
      const result = await db.collection('memberImports').orderBy('createdAt', 'desc').limit(10).get();
      return res.json({ imports: result.docs.map((doc) => { const data = doc.data(); return { id: doc.id,
        fileName: data.fileName, createdAt: data.createdAt.toDate().toISOString(), status: data.status,
        counts: data.counts, resultCounts: data.resultCounts ?? null, processed: data.next }; }) });
    } catch (error) { return failure(res, error); }
  });
  router.get('/:id/resume', async (req, res) => {
    try {
      if (!/^[A-Za-z0-9]{20}$/.test(req.params.id)) throw new Error('invalid_import');
      const job = (await db.collection('memberImports').doc(req.params.id).get()).data();
      if (!job || job.createdBy !== req.user.uid) throw new Error('invalid_import');
      const results = await db.collection('memberImports').doc(req.params.id).collection('rows').orderBy('row').limit(1000).get();
      return res.json({ results: results.docs.map((doc) => doc.data()), importId: req.params.id, counts: job.counts, errors: job.errors,
        rows: JSON.parse(job.rowsJSON).map(({ expected, ...row }) => row),
        confirmed: job.status !== 'preview', complete: job.status === 'completed',
        processed: job.next, updateExisting: job.updateExisting === true });
    } catch (error) { return failure(res, error); }
  });
  router.get('/:id/report', async (req, res) => {
    try {
      if (!/^[A-Za-z0-9]{20}$/.test(req.params.id)) throw new Error('invalid_import');
      const ref = db.collection('memberImports').doc(req.params.id);
      if (!(await ref.get()).exists) throw new Error('invalid_import');
      const rows = await ref.collection('rows').orderBy('row').limit(1000).get();
      return res.json({ rows: rows.docs.map((row) => row.data()) });
    } catch (error) { return failure(res, error); }
  });
  return router;
}
function pick(body, keys) { return Object.fromEntries(keys.map((key) => [key, body?.[key]])); }
function failure(res, error) {
  const known = ['invalid_file', 'parser_busy', 'file_too_complex', 'unsafe_workbook', 'too_many_rows', 'too_many_sheets',
    'invalid_mapping', 'invalid_upload', 'upload_expired', 'invalid_sheet', 'invalid_import', 'preview_expired', 'confirmation_changed'];
  return res.status(known.includes(error.message) ? 400 : 503).json({ error: known.includes(error.message) ? error.message : 'service_unavailable' });
}
module.exports = createImportRouter;
