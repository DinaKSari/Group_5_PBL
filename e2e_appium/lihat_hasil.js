/** Tampilkan ringkasan PASS/FAIL dari laporan WebdriverIO JSON */
const fs = require('fs');
const path = require('path');

const file = path.join(__dirname, 'test-results', 'wdio-0-0-json-reporter.json');
if (!fs.existsSync(file)) {
  console.log('BELUM ADA HASIL. Jalankan: npm test');
  process.exit(0);
}

const data = JSON.parse(fs.readFileSync(file, 'utf8'));
const tests = (data.suites || []).flatMap((s) => s.tests || []);

console.log('============================================================');
console.log(' HASIL PENGUJIAN APPIUM — LETTUGROW');
console.log('============================================================');
console.log(` Waktu : ${data.start} s/d ${data.end}`);
console.log(` Total : ${tests.length} test case`);
console.log('------------------------------------------------------------');
console.log(' ID        | STATUS | NAMA TEST');
console.log('------------------------------------------------------------');
tests.forEach((t, i) => {
  const id = `TC-${String(i + 1).padStart(3, '0')}`;
  const status = (t.state || '?').toUpperCase();
  const name = (t.name || '').replace(/^Testing 4 [^\s]*\s*/, '').slice(0, 48);
  console.log(` ${id.padEnd(9)} | ${status.padEnd(6)} | ${name}`);
});
const pass = tests.filter((t) => t.state === 'passed').length;
const fail = tests.filter((t) => t.state === 'failed').length;
console.log('------------------------------------------------------------');
console.log(` PASS: ${pass}   FAIL: ${fail}   TOTAL: ${tests.length}`);
console.log(` PERSENTASE BERHASIL: ${tests.length ? Math.round((pass / tests.length) * 100) : 0}%`);
console.log('============================================================');
