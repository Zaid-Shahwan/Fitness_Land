const { Worker } = require('node:worker_threads');
const path = require('node:path');
let running = 0;
function parseUpload(buffer, extension) {
  if (!['xlsx', 'csv'].includes(extension) || !Buffer.isBuffer(buffer) || !buffer.length || buffer.length > 5 * 1024 * 1024) {
    return Promise.reject(new Error('invalid_file'));
  }
  if (running >= 2) return Promise.reject(new Error('parser_busy'));
  running++;
  return new Promise((resolve, reject) => {
    const worker = new Worker(path.join(__dirname, 'spreadsheet-worker.js'), {
      workerData: { buffer, extension }, resourceLimits: { maxOldGenerationSizeMb: 128 },
    });
    let settled = false;
    const finish = (error, data) => {
      if (settled) return;
      settled = true; running--; clearTimeout(timer); void worker.terminate();
      if (error) reject(error); else resolve(data);
    };
    const timer = setTimeout(() => finish(new Error('file_too_complex')), 15000);
    worker.once('message', (message) => finish(message.error ? new Error(message.error) : null, message.sheets));
    worker.once('error', () => finish(new Error('invalid_file')));
    worker.once('exit', () => { if (!settled) finish(new Error('invalid_file')); });
  });
}
module.exports = { parseUpload };
