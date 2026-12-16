const test = require('node:test');
const assert = require('node:assert/strict');
const crypto = require('node:crypto');
const ExcelJS = require('exceljs');
const { parseUpload } = require('../services/spreadsheet');
const { normalizeRows, parseDate, fingerprint, memberFields } = require('../services/member-import-data');
const { commitRow, confirmImport, createPreview } = require('../services/member-import');
const mapping = { membershipNumber: 0, fullName: 1, email: 2, planId: 3, startDate: 4, expirationDate: 5 };
const table = [['Number','Name','Email','Plan','Start','End'], ['FL001','عضو تجريبي','USER@EXAMPLE.COM','monthly','2026-11-01','2026-11-30']];
function memoryDb() {
  const data = new Map(); let queue = Promise.resolve();
  const snapshot = (path) => ({ id: path.split('/').pop(), ref: doc(path), exists: data.has(path), data: () => data.get(path) });
  function doc(path) {
    return { path, id: path.split('/').pop(), collection: (name) => collection(`${path}/${name}`), get: async () => snapshot(path),
      create: async (value) => { assert.equal(data.has(path), false); data.set(path, value); },
      update: async (value) => { assert.equal(data.has(path), true); data.set(path, { ...data.get(path), ...value }); } };
  }
  function collection(path, filters = [], max = Infinity) {
    return { doc: (id = crypto.randomBytes(10).toString('hex')) => doc(`${path}/${id}`),
      where: (field, op, value) => collection(path, [...filters, [field, value]], max),
      limit: (value) => collection(path, filters, value),
      get: async () => {
        const docs = [...data.keys()].filter((key) => key.startsWith(`${path}/`) && !key.slice(path.length + 1).includes('/') &&
          filters.every(([field, value]) => data.get(key)[field] === value)).slice(0, max).map(snapshot);
        return { docs, size: docs.length, empty: !docs.length };
      },
    };
  }
  const db = { collection, runTransaction(callback) {
    const run = queue.then(async () => {
      const writes = [];
      const result = await callback({ get: (ref) => ref.get(),
        create: (ref, value) => { if (data.has(ref.path)) throw new Error('already_exists'); writes.push(() => data.set(ref.path, value)); },
        set: (ref, value) => writes.push(() => data.set(ref.path, value)),
        update: (ref, value) => writes.push(() => data.set(ref.path, { ...data.get(ref.path), ...value })),
      });
      writes.forEach((write) => write()); return result;
    }); queue = run.catch(() => {}); return run;
  } };
  return { db, data };
}
function setup(row) {
  const f = memoryDb(); const jobRef = f.db.collection('memberImports').doc('12345678901234567890');
  f.data.set(jobRef.path, { createdBy:'admin', status:'running', next:0, counts:{total:1}, rowsJSON:JSON.stringify([row]),
    updateExisting:false, resultCounts:{imported:0,updated:0,skipped:0,invalid:0,failed:0}, expiresAt:new Date(Date.now()+60000) });
  return { ...f, jobRef, row, index:0, uid:'admin', updateExisting:false };
}

test('CSV upload handles UTF-8 BOM, quoting and Arabic names', async () => {
  const sheets = await parseUpload(Buffer.from('\uFEFFNumber,Name,Email\nFL001,"اسم, عضو",a@example.com\n'), 'csv');
  assert.equal(sheets[0].rows[0][0], 'Number'); assert.equal(sheets[0].rows[1][1], 'اسم, عضو');
});
test('XLSX upload reads real workbook dates without executing formulas', async () => {
  const workbook = new ExcelJS.Workbook(); const sheet = workbook.addWorksheet('Members');
  sheet.addRow(['Number','Date','Formula']); sheet.addRow(['FL001',new Date('2026-11-01T00:00:00Z'),{ formula:'1+1',result:2 }]);
  const sheets = await parseUpload(Buffer.from(await workbook.xlsx.writeBuffer()), 'xlsx');
  assert.equal(sheets[0].rows[1][1], '2026-11-01'); assert.equal(sheets[0].rows[1][2], '#UNSUPPORTED_CELL');
});
test('unsupported file types and row limits fail closed', async () => {
  await assert.rejects(parseUpload(Buffer.from('bad'), 'xls'));
  await assert.rejects(parseUpload(Buffer.from('bad'), 'xlsx'));
  await assert.rejects(parseUpload(Buffer.from('Header\n' + 'row\n'.repeat(1001)), 'csv'));
});
test('mapping validates required and duplicate columns', () => {
  assert.throws(() => normalizeRows(table, { ...mapping, fullName:0 }), /invalid_mapping/);
  const rows = normalizeRows(table, mapping); assert.equal(rows[0].data.email, 'user@example.com'); assert.deepEqual(rows[0].errors, []);
});
test('every duplicate row is rejected and dates do not roll over', () => {
  const rows = normalizeRows([...table, table[1]], mapping);
  assert.ok(rows.every((row) => row.errors.includes('duplicate_email') && row.errors.includes('duplicate_membership_number')));
  assert.equal(parseDate('2026-02-30'), null); assert.equal(parseDate('11/06/2026'), null);
  assert.equal(memberFields(normalizeRows(table,mapping)[0].data).expiresAt.toISOString(), '2026-12-01T00:00:00.000Z');
});
test('preview checks existing Firebase accounts without changing member data', async () => {
  const f=memoryDb(); const uploadId=crypto.randomUUID();
  f.data.set(`importUploads/${uploadId}`,{createdBy:'admin',expiresAt:new Date(Date.now()+60000),sheetsJSON:JSON.stringify([{name:'Sheet',rows:table}]),fileName:'members.csv'});
  const preview=await createPreview({db:f.db,auth:{getUserByEmail:async()=>({uid:'existing'})},uid:'admin',uploadId,sheetName:'Sheet',mapping});
  assert.equal(preview.rows[0].action,'invalid'); assert.ok(preview.rows[0].errors.includes('auth_account_exists'));
  assert.equal([...f.data.keys()].some((key)=>key.startsWith('members/')),false);
});
test('confirmation is idempotent and does not issue activation codes', async () => {
  const row={...normalizeRows(table,mapping)[0],action:'create'}; const f=setup(row);
  const [first, second]=await Promise.all([commitRow(f),commitRow(f)]);
  assert.equal(first.result,'imported'); assert.equal(first.activationCode,undefined);
  assert.equal(second.replayed,true); assert.equal(second.activationCode,undefined);
  assert.equal(f.data.get(f.jobRef.path).resultCounts.imported,1);
  assert.equal(f.data.has('memberActivations/FL001'),false);
  assert.equal(f.data.get('members/FL001').status,'pending_activation');
});
test('existing members are skipped unless updates were explicitly confirmed', async () => {
  const member={...memberFields(normalizeRows(table,mapping)[0].data),uid:'existing',status:'active'};
  const row={...normalizeRows(table,mapping)[0],action:'existing',expected:fingerprint(member)}; const f=setup(row);
  f.data.set('members/FL001',member);
  assert.equal((await commitRow(f)).result,'skipped'); assert.equal(f.data.has('memberActivations/FL001'),false);
});
test('explicit updates preserve UID and never regenerate activation codes', async () => {
  const member={...memberFields(normalizeRows(table,mapping)[0].data),uid:'existing',status:'active'};
  const row={...normalizeRows(table,mapping)[0],action:'existing',expected:fingerprint(member)}; row.data.fullName='Updated Name';
  const f=setup(row);f.data.set('members/FL001',member);
  f.data.get(f.jobRef.path).updateExisting=true;
  const result=await commitRow({...f,updateExisting:true});
  assert.equal(result.result,'updated');assert.equal(f.data.get('members/FL001').uid,'existing');assert.equal(result.activationCode,undefined);
});
test('changed members are rejected after preview', async () => {
  const member={...memberFields(normalizeRows(table,mapping)[0].data),uid:'existing',status:'active'};
  const row={...normalizeRows(table,mapping)[0],action:'existing',expected:fingerprint(member)};const f=setup(row);
  f.data.set('members/FL001',{...member,fullName:'Changed elsewhere'});
  f.data.get(f.jobRef.path).updateExisting=true;
  assert.equal((await commitRow({...f,updateExisting:true})).result,'failed');
});
test('import confirmation cannot change owner or update choice midway', async () => {
  const row={...normalizeRows(table,mapping)[0],action:'create'};const f=setup(row);
  await assert.rejects(confirmImport({db:f.db,uid:'other',importId:f.jobRef.id,updateExisting:false}),/invalid_import/);
  await assert.rejects(confirmImport({db:f.db,uid:'admin',importId:f.jobRef.id,updateExisting:true}),/confirmation_changed/);
});

test('full confirmation resumes safely after a completed response is lost', async () => {
  const row={...normalizeRows(table,mapping)[0],action:'create'};const f=setup(row);
  f.data.get(f.jobRef.path).status='preview';
  const auth={getUserByEmail:async()=>{throw Object.assign(new Error(),{code:'auth/user-not-found'});}};
  const args={db:f.db,auth,uid:'admin',importId:f.jobRef.id,updateExisting:false};
  const result=await confirmImport(args);assert.equal(result.complete,true);assert.equal(result.results[0].result,'imported');
  const repeated=await confirmImport(args);assert.equal(repeated.complete,true);assert.deepEqual(repeated.results,[]);
  assert.equal([...f.data.keys()].filter((key)=>key.startsWith('members/')).length,1);
});
test('unmapped phone data is preserved during approved updates', async () => {
  const member={...memberFields(normalizeRows(table,mapping)[0].data),phoneNumber:'+962790000000',uid:'existing',status:'active'};
  const row={...normalizeRows(table,mapping)[0],action:'existing',expected:fingerprint(member)};const f=setup(row);
  f.data.set('members/FL001',member);f.data.get(f.jobRef.path).updateExisting=true;
  await commitRow({...f,updateExisting:true});assert.equal(f.data.get('members/FL001').phoneNumber,member.phoneNumber);
});
test('gym sheet without an email column can update an existing member with a contact email', async () => {
  const member = { ...memberFields(normalizeRows(table, mapping)[0].data), uid: 'existing', status: 'active' };
  const row = normalizeRows(table, mapping)[0];
  row.data.email = '';
  row.data.fullName = 'Updated Name';
  row.action = 'existing';
  row.expected = fingerprint(member);
  const f = setup(row);
  f.data.set('members/FL001', member);
  f.data.get(f.jobRef.path).updateExisting = true;
  const result = await commitRow({ ...f, updateExisting: true });
  assert.equal(result.result, 'updated');
  assert.equal(f.data.get('members/FL001').email, member.email);
  assert.equal(f.data.get('members/FL001').fullName, 'Updated Name');
});

test('preview rejects absent, malformed and expired upload timestamps', async () => {
  for (const expiresAt of [undefined, 'invalid', new Date(0)]) {
    const f = memoryDb(); const uploadId = crypto.randomUUID();
    f.data.set('importUploads/' + uploadId, {
      createdBy: 'admin', expiresAt, sheetsJSON: JSON.stringify([{name: 'Sheet', rows: table}]), fileName: 'members.csv',
    });
    await assert.rejects(createPreview({db: f.db, uid: 'admin', uploadId, sheetName: 'Sheet', mapping}), /upload_expired/);
    assert.equal([...f.data.keys()].some((key) => key.startsWith('memberImports/')), false);
  }
});

test('a job expiring during processing cannot write another member', async () => {
  const row = {...normalizeRows(table, mapping)[0], action: 'create'};
  const f = setup(row);
  f.data.get(f.jobRef.path).expiresAt = new Date(0);
  await assert.rejects(commitRow(f), /preview_expired/);
  assert.equal(f.data.has('members/FL001'), false);
  assert.equal(f.data.get(f.jobRef.path).next, 0);
});
