import { test as setup, expect } from '@playwright/test';
import path from 'path';

const USER = process.env.ADMIN_USERNAME!;
const PASS = process.env.ADMIN_PASSWORD!;
const AUTH_FILE = path.join(__dirname, '../playwright/.auth/admin.json');

/**
 * Login SATU kali untuk seluruh suite.
 * Flask-Limiter membatasi POST /admin/ menjadi 5 request/menit,
 * jadi test lain harus memakai session yang sudah tersimpan (storageState).
 */
setup('login admin & simpan session', async ({ page }) => {
  await page.goto('/admin/');
  await page.getByLabel('Nama pengguna').fill(USER);
  await page.getByLabel('Kata sandi').fill(PASS);
  await page.getByRole('button', { name: 'Masuk' }).click();
  await expect(page).toHaveURL(/\/admin\/dashboard/);
  await expect(page.getByRole('heading', { name: 'Dashboard' })).toBeVisible();
  await page.context().storageState({ path: AUTH_FILE });
});
