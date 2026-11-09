const test = require('node:test');
const assert = require('node:assert/strict');
const { adaptGymExport } = require('../services/gym-export');
const { normalizeRows } = require('../services/member-import-data');
test('gym export preserves short IDs and maps names, dates and expired status without email', () => {
  const sheet = { rows: [
    ['FIRSTNAME','LASTNAME','MIDDLENAME','BARCODE','CELL_PHONE','MEMBERSHIP_EXP_DATE','MEMBERSHIP_START_DATE','CURRENT_STATUS','BDAY','CUSTOMER_CUSTOM_TYPE'],
    ['First','Last','Middle','07','','30/11/2026','01/11/2026','TERMINATED','','Category'],
  ] };
  const converted = adaptGymExport(sheet);
  const rows = normalizeRows(converted.rows, Object.fromEntries(converted.rows[0].map((name,index)=>[name,index])));
  assert.deepEqual(rows[0].errors, []);
  assert.equal(rows[0].data.membershipNumber, '07');
  assert.equal(rows[0].data.fullName, 'First Middle Last');
  assert.equal(rows[0].data.expirationDate, '2026-11-30');
  assert.equal(rows[0].data.status, 'expired');
  assert.equal(rows[0].data.memberCategory, 'Category');
  assert.equal(rows[0].data.email, '');assert.equal(rows[0].data.planId, '');
  assert.equal(sheet.rows[1][5], '30/11/2026');
});
test('generic files are not silently interpreted as the gym export', () => {
  const sheet = { rows: [['Name','Date'],['Person','01/02/2026']] };
  assert.equal(adaptGymExport(sheet), sheet);
});
