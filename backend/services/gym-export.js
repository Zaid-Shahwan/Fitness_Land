const { parseDate } = require('./member-import-data');
// This named export schema is known from the supplied gym sample. Generic CSV
// imports keep their existing column-mapping behavior and ISO date validation.
function adaptGymExport(sheet) {
  const headers = sheet.rows[0].map(value => String(value).trim().toUpperCase());
  const required = ['FIRSTNAME', 'MIDDLENAME', 'LASTNAME', 'BARCODE', 'CELL_PHONE', 'MEMBERSHIP_START_DATE', 'MEMBERSHIP_EXP_DATE', 'CURRENT_STATUS'];
  if (!required.every(name => headers.includes(name))) return sheet;
  function date(value) {
    const match = /^(\d{2})\/(\d{2})\/(\d{4})$/.exec(value);
    if (!match) return value;
    const iso = `${match[3]}-${match[2]}-${match[1]}`;
    return parseDate(iso) ? iso : value;
  }
  return { ...sheet, sourceFormat: 'gym-export', rows: [
    ['membershipNumber', 'fullName', 'phoneNumber', 'startDate', 'expirationDate', 'status', 'memberCategory'],
    ...sheet.rows.slice(1).map(row => {
      const get = name => String(row[headers.indexOf(name)] ?? '').trim();
      const status = get('CURRENT_STATUS');
      return [get('BARCODE'), ['FIRSTNAME', 'MIDDLENAME', 'LASTNAME'].map(get).filter(Boolean).join(' '),
        get('CELL_PHONE'), date(get('MEMBERSHIP_START_DATE')), date(get('MEMBERSHIP_EXP_DATE')),
        status === 'TERMINATED' ? 'expired' : status === 'OK' ? 'active' : status, get('CUSTOMER_CUSTOM_TYPE')];
    }),
  ] };
}
module.exports = { adaptGymExport };
