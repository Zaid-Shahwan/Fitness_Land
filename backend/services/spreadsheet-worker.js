const { parentPort, workerData } = require('node:worker_threads');
const { parse } = require('csv-parse/sync');
const yauzl = require('yauzl');

async function validateZip(buffer) {
  await new Promise((resolve, reject) => {
    yauzl.fromBuffer(buffer, { lazyEntries: true }, (error, zip) => {
      if (error) return reject(error);
      let size = 0; let entries = 0;
      const fail = (error) => { zip.close(); reject(error); };
      zip.on('error', fail); zip.on('end', resolve);
      zip.on('entry', (entry) => {
        if (++entries > 1000 || (entry.generalPurposeBitFlag & 1) || entry.uncompressedSize > 20 * 1024 * 1024 ||
            /vbaProject|externalLinks/i.test(entry.fileName)) return fail(new Error('unsafe_workbook'));
        if (/\/$/.test(entry.fileName)) return zip.readEntry();
        zip.openReadStream(entry, (error, stream) => {
          if (error) return fail(error);
          stream.on('data', (chunk) => {
            size += chunk.length;
            if (size > 20 * 1024 * 1024) { stream.destroy(); fail(new Error('file_too_complex')); }
          });
          stream.on('error', fail); stream.on('end', () => zip.readEntry());
        });
      });
      zip.readEntry();
    });
  });
}
function cellText(value) {
  if (value == null) return '';
  if (value instanceof Date) return value.toISOString().slice(0, 10);
  if (typeof value === 'object') {
    if (value.formula || value.sharedFormula || value.hyperlink || value.error) return '#UNSUPPORTED_CELL';
    if (value.richText) return value.richText.map((part) => part.text).join('');
    return '#UNSUPPORTED_CELL';
  }
  return String(value);
}
async function main() {
  const buffer = Buffer.from(workerData.buffer);
  let sheets;
  if (workerData.extension === 'csv') {
    const text = new TextDecoder('utf-8', { fatal: true }).decode(buffer);
    const rows = parse(text, { bom: true, skip_empty_lines: false, relax_column_count: true, max_record_size: 32000 });
    sheets = [{ name: 'CSV', rows }];
  } else {
    const ExcelJS = require('exceljs');
    if (buffer.readUInt32LE(0) !== 0x04034b50) throw new Error('invalid_file');
    await validateZip(buffer);
    const workbook = new ExcelJS.Workbook();
    await workbook.xlsx.load(buffer);
    if (workbook.worksheets.length > 10) throw new Error('too_many_sheets');
    sheets = workbook.worksheets.map((sheet) => {
      if (sheet.rowCount > 1001 || sheet.columnCount > 50) throw new Error('too_many_rows');
      const rows = [];
      sheet.eachRow({ includeEmpty: true }, (row) => {
        rows.push(Array.from({ length: sheet.columnCount }, (_, i) => cellText(row.getCell(i + 1).value)));
      });
      return { name: sheet.name, rows };
    });
  }
  let total = 0;
  for (const sheet of sheets) {
    sheet.headerRow = 1;
    while (sheet.rows.length && sheet.rows[0].every((v) => !String(v).trim())) { sheet.rows.shift(); sheet.headerRow++; }
    total += sheet.rows.length;
    if (total > 1001 || sheet.rows.some((row) => row.length > 50 || row.some((v) => String(v).length > 500))) throw new Error('too_many_rows');
  }
  sheets = sheets.filter((sheet) => sheet.rows.length > 1);
  if (!sheets.length || Buffer.byteLength(JSON.stringify(sheets)) > 650000) throw new Error('invalid_file');
  parentPort.postMessage({ sheets });
}
main().catch((error) => parentPort.postMessage({ error: ['too_many_rows', 'too_many_sheets', 'file_too_complex', 'unsafe_workbook'].includes(error.message) ? error.message : 'invalid_file' }));
