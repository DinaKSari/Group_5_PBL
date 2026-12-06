import { test, expect } from '@playwright/test';
import path from 'path';

const USER = process.env.ADMIN_USERNAME!;
const PASS = process.env.ADMIN_PASSWORD!;
const AUTH_FILE = path.join(__dirname, '../playwright/.auth/admin.json');

test.describe('A. Authentication — Dashboard Admin Flask', () => {
  test('A1 halaman login dapat dibuka dengan field yang benar', async ({ page }) => {
    await page.goto('/admin/');
    await expect(page.getByRole('heading', { name: 'Login Admin' })).toBeVisible();
    await expect(page.getByLabel('Nama pengguna')).toBeVisible();
    await expect(page.getByLabel('Kata sandi')).toBeVisible();
    await expect(page.getByRole('button', { name: 'Masuk' })).toBeVisible();
  });

  test('A3 login dengan kredensial salah → pesan error', async ({ page }) => {
    await page.goto('/admin/');
    await page.getByLabel('Nama pengguna').fill(USER);
    await page.getByLabel('Kata sandi').fill('password_salah_12345');
    await page.getByRole('button', { name: 'Masuk' }).click();
    await expect(page.getByText('Nama pengguna atau kata sandi salah.')).toBeVisible();
  });

  test('A4 validasi input kosong → form tidak terkirim', async ({ page }) => {
    await page.goto('/admin/');
    const username = page.getByLabel('Nama pengguna');
    const password = page.getByLabel('Kata sandi');
    await expect(username).toHaveAttribute('required', '');
    await expect(password).toHaveAttribute('required', '');
    await page.getByRole('button', { name: 'Masuk' }).click();
    await expect(page).toHaveURL(/\/admin\/?(\?next=.*)?$/);
  });

  test.describe('dengan session login', () => {
    test.use({ storageState: AUTH_FILE });

    // Login sukses diverifikasi sekali di auth.setup.ts (A2 = verifikasi session)
    test('A2 session login valid → dashboard dapat diakses', async ({ page }) => {
      await page.goto('/admin/dashboard');
      await expect(page).toHaveURL(/\/admin\/dashboard/);
      await expect(page.getByRole('heading', { name: 'Dashboard' })).toBeVisible();
      await expect(page.getByText('Pengguna terdaftar')).toBeVisible();
      await expect(page.getByText('Total prediksi')).toBeVisible();
      await expect(page.locator('.card span', { hasText: 'Data sensor' })).toBeVisible();
    });

    test('A5 logout → session hilang dan kembali ke login', async ({ page }) => {
      await page.goto('/admin/dashboard');
      await expect(page).toHaveURL(/\/admin\/dashboard/);
      await page.getByRole('button', { name: 'Keluar' }).click();
      await expect(page).toHaveURL(/\/admin\/?$/);
      await expect(page.getByRole('heading', { name: 'Login Admin' })).toBeVisible();
    });
  });

  test('A6 halaman protected tanpa login → redirect ke login', async ({ page }) => {
    await page.goto('/admin/dashboard');
    await expect(page).toHaveURL(/\/admin\/?(\?next=.*)?$/);
    await expect(page.getByRole('heading', { name: 'Login Admin' })).toBeVisible();
  });
});
