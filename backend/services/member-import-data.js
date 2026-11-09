const crypto = require('node:crypto');
const { dateOf } = require('./activation');
const { membershipState } = require('./membership-lifecycle');
const fields = ['membershipNumber', 'fullName', 'email', 'phoneNumber', 'planId', 'startDate', 'expirationDate', 'status', 'memberCategory'];
const requiredFields = ['membershipNumber', 'fullName', 'startDate', 'expirationDate'];
const emailKey = (email) => crypto.createHash('sha256').update(email).digest('hex');
function parseDate(value) {
  if (!/^\d{4}-\d{2}-\d{2}$/.test(value)) return null;
  const result = new Date(`${value}T00:00:00.000Z`);
  return Number.isFinite(result.getTime()) && result.toISOString().slice(0, 10) === value ? result : null;
}
function fingerprint(data) {
  return crypto.createHash('sha256').update(JSON.stringify({
    ...data, createdAt: dateOf(data.createdAt)?.toISOString() ?? null,
    updatedAt: dateOf(data.updatedAt)?.toISOString() ?? null,
  })).digest('hex');
}
function normalizeRows(rows, mapping, headerRow = 1) {
  if (!mapping || typeof mapping !== 'object' || Array.isArray(mapping)) throw new Error('invalid_mapping');
  const columns = Object.values(mapping);
  if (Object.keys(mapping).some((key) => !fields.includes(key)) || columns.some((v) => !Number.isInteger(v) || v < 0 || v >= 50) ||
      new Set(columns).size !== columns.length || requiredFields.some((key) => !Number.isInteger(mapping[key]))) throw new Error('invalid_mapping');
  const prepared = rows.slice(1).map((cells, index) => {
    const data = Object.fromEntries(fields.map((field) => [field, String(cells[mapping[field]] ?? '').trim()]));
    data.membershipNumber = data.membershipNumber.toUpperCase(); data.email = data.email.toLowerCase();
    const errors = [];
    if (requiredFields.some((field) => !data[field])) errors.push('missing_fields');
    if (!/^[A-Z0-9-]{1,30}$/.test(data.membershipNumber)) errors.push('invalid_membership_number');
    if (data.email && (!/^[^\s@]+@[^\s@]+\.[^\s@]+$/.test(data.email) || data.email.length > 254)) errors.push('invalid_email');
    if (data.fullName.length < 2 || data.fullName.length > 100) errors.push('invalid_name');
    if (data.planId.length > 100) errors.push('invalid_plan');
    if (data.phoneNumber && !/^[+\d ()-]{7,20}$/.test(data.phoneNumber)) errors.push('invalid_phone');
    const start = parseDate(data.startDate); const end = parseDate(data.expirationDate);
    if (!start || !end || end < start) errors.push('invalid_dates');
    if (data.status && !['active', 'expired', 'suspended', 'cancelled', 'pending_activation'].includes(data.status)) errors.push('invalid_status');
    if (Object.values(data).some((v) => /#UNSUPPORTED_CELL|^[=]/.test(v))) errors.push('unsupported_cell');
    return { row: index + headerRow + 1, data, errors, mappedPhone: Number.isInteger(mapping.phoneNumber) };
  }).filter((row) => Object.values(row.data).some(Boolean));
  for (const field of ['membershipNumber', 'email']) {
    const counts = new Map();
    for (const row of prepared) if (row.data[field]) counts.set(row.data[field], (counts.get(row.data[field]) || 0) + 1);
    for (const row of prepared) if (counts.get(row.data[field]) > 1) row.errors.push(field === 'email' ? 'duplicate_email' : 'duplicate_membership_number');
  }
  return prepared;
}
function memberFields(row) {
  const start = parseDate(row.startDate);
  const end = new Date(parseDate(row.expirationDate).getTime() + 86400000);
  return { membershipNumber: row.membershipNumber, fullName: row.fullName, email: row.email,
    phoneNumber: row.phoneNumber, planId: row.planId, memberCategory: row.memberCategory || '', startDate: row.startDate, expirationDate: row.expirationDate, startsAt: start, expiresAt: end,
    durationDays: Math.ceil((end - start) / 86400000) };
}
function effectiveStatus(member, now = Date.now()) {
  return membershipState(member, new Date(now)).status;
}
function safeMember(id, member) {
  return { id, membershipNumber: member.membershipNumber || id, fullName: member.fullName ?? '',
    email: member.email ?? '', memberCategory: member.memberCategory ?? '', phoneNumber: member.phoneNumber ?? '', planId: member.planId ?? '',
    status: effectiveStatus(member), activated: Boolean(member.uid), expirationDate: member.expirationDate || null,
    startsAt: dateOf(member.startsAt)?.toISOString() ?? null, expiresAt: dateOf(member.expiresAt)?.toISOString() ?? null,
    createdAt: dateOf(member.createdAt)?.toISOString() ?? null,
    updatedAt: dateOf(member.updatedAt)?.toISOString() ?? null,
    remainingDays: membershipState(member).remainingDays,
    cleanupEligible: membershipState(member).cleanupEligible,
    cleanupEligibleAt: membershipState(member).cleanupEligibleAt };
}
function newCode() {
  const activationCode = crypto.randomBytes(16).toString('hex').toUpperCase();
  return { activationCode, secret: { activationCodeHash: crypto.createHash('sha256').update(activationCode).digest('hex'),
    activationCodeExpiresAt: new Date(Date.now() + 7 * 86400000) } };
}
module.exports = { fields, requiredFields, emailKey, parseDate, fingerprint, normalizeRows, memberFields, safeMember, effectiveStatus, newCode };
