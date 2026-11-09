const crypto = require('node:crypto');
const { promisify } = require('node:util');
const scrypt = promisify(crypto.scrypt);
const options = { N: 32768, r: 8, p: 1, maxmem: 64 * 1024 * 1024 };
let running = 0;
async function derive(password, salt) {
  if (running >= 4) throw new Error('password_service_busy');
  running++;
  try { return await scrypt(password, salt, 32, options); }
  finally { running--; }
}
function validPassword(value) { return typeof value === 'string' && value.length >= 8 && value.length <= 128; }
async function hashPassword(password) {
  if (!validPassword(password)) throw new Error('invalid_password');
  const salt = crypto.randomBytes(16).toString('hex');
  return { algorithm: 'scrypt-v1', salt, hash: (await derive(password, salt)).toString('hex') };
}
async function verifyPassword(password, record) {
  if (!validPassword(password)) return false;
  const valid = record?.algorithm === 'scrypt-v1' && /^[a-f0-9]{32}$/.test(record.salt) && /^[a-f0-9]{64}$/.test(record.hash);
  // Unknown accounts perform the same expensive operation as known accounts.
  const computed = await derive(password, valid ? record.salt : '0'.repeat(32));
  return crypto.timingSafeEqual(computed, Buffer.from(valid ? record.hash : '0'.repeat(64), 'hex')) && Boolean(valid);
}
module.exports = { hashPassword, verifyPassword, validPassword };
