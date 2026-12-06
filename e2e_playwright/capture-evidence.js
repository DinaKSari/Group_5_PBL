/** Ambil screenshot bukti aktual (PASS) untuk dokumentasi Testing_Playwright */
require('dotenv').config();
const { chromium } = require('@playwright/test');
const path = require('path');

const OUT = path.join(__dirname, '..', 'Testing_Playwright');
const USER = process.env.ADMIN_USERNAME;
const PASS = process.env.ADMIN_PASSWORD;
const BASE = process.env.BASE_URL || 'http://127.0.0.1:8000';

(async () => {
  const browser = await chromium.launch();
  const ctx = await browser.newContext({ locale: 'id-ID', viewport: { width: 1366, height: 900 } });
  const page = await ctx.newPage();

  await page.goto(`${BASE}/admin/`);
  await page.screenshot({ path: path.join(OUT, 'image-15.png'), fullPage: true }); // login page

  await page.getByLabel('Nama pengguna').fill(USER);
  await page.getByLabel('Kata sandi').fill(PASS);
  await page.getByRole('button', { name: 'Masuk' }).click();
  await page.waitForURL(/\/admin\/dashboard/);
  await page.screenshot({ path: path.join(OUT, 'image-16.png'), fullPage: true }); // dashboard

  await page.goto(`${BASE}/admin/predictions`);
  await page.screenshot({ path: path.join(OUT, 'image-17.png'), fullPage: true }); // predictions

  await page.goto(`${BASE}/admin/sensors`);
  await page.screenshot({ path: path.join(OUT, 'image-18.png'), fullPage: true }); // sensors

  await page.goto(`${BASE}/api/health`);
  await page.screenshot({ path: path.join(OUT, 'image-19.png'), fullPage: true }); // health JSON

  await browser.close();
  console.log('Bukti screenshot tersimpan: image-15.png ... image-19.png');
})();
