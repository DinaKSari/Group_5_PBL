import { test, expect } from '@playwright/test';
import path from 'path';

const AUTH_FILE = path.join(__dirname, '../playwright/.auth/admin.json');

// Semua test di file ini memakai session hasil auth.setup.ts
// (menghindari rate-limit Flask-Limiter: 5 login POST / menit).
test.use({ storageState: AUTH_FILE });

test.describe('B. Dashboard & Navigasi', () => {

  test('B1 dashboard dapat dibuka & komponen utama tampil', async ({ page }) => {
    await page.goto('/admin/dashboard');
    await expect(page.getByRole('heading', { name: 'Dashboard' })).toBeVisible();
    await expect(page.getByRole('navigation')).toBeVisible();
    await expect(page.getByText('Aktivitas terbaru')).toBeVisible();
  });

  test('B2 tidak ada error JavaScript kritis saat dashboard dimuat', async ({ page }) => {
    const errors: string[] = [];
    page.on('pageerror', (e) => errors.push(e.message));
    await page.goto('/admin/dashboard');
    await page.waitForLoadState('networkidle');
    expect(errors).toEqual([]);
  });

  test('B3 menu navigasi berpindah halaman dengan benar', async ({ page }) => {
    await page.goto('/admin/dashboard');
    const nav = page.getByRole('navigation');
    await nav.getByRole('link', { name: 'Prediksi' }).click();
    await expect(page).toHaveURL(/\/admin\/predictions/);
    await expect(page.getByRole('heading', { name: 'Data Prediksi' })).toBeVisible();

    await nav.getByRole('link', { name: 'Data Sensor' }).click();
    await expect(page).toHaveURL(/\/admin\/sensors/);
    await expect(page.getByRole('heading', { name: 'Data Sensor' })).toBeVisible();

    await nav.getByRole('link', { name: 'Log Aktivitas' }).click();
    await expect(page).toHaveURL(/\/admin\/activity/);
  });

  test('B4 halaman Pengguna dapat dibuka', async ({ page }) => {
    await page.goto('/admin/dashboard');
    await page.getByRole('navigation').getByRole('link', { name: 'Pengguna' }).click();
    await expect(page).toHaveURL(/\/admin\/users/);
    await expect(page.getByRole('heading', { name: 'Pengguna' })).toBeVisible();
  });
});

test.describe('E/F. Riwayat & Sensor — kondisi data', () => {

  test('E1 riwayat prediksi menampilkan data atau empty state', async ({ page }) => {
    await page.goto('/admin/predictions');
    const table = page.locator('table');
    await expect(table).toBeVisible();
    const rows = await table.locator('tbody tr').count();
    expect(rows).toBeGreaterThan(0);
    const body = await table.locator('tbody').innerText();
    expect(
      body.includes('Belum ada data prediksi.') || body.includes('hari'),
    ).toBeTruthy();
  });

  test('F1 data sensor menampilkan data atau empty state', async ({ page }) => {
    await page.goto('/admin/sensors');
    const table = page.locator('table');
    await expect(table).toBeVisible();
    const body = await table.locator('tbody').innerText();
    expect(
      body.includes('Belum ada data sensor.') || body.includes('manual'),
    ).toBeTruthy();
  });
});

test.describe('D. API Health (tanpa auth)', () => {
  test('D1 GET /api/health mengembalikan status ok & 3 model loaded', async ({ request }) => {
    const res = await request.get('/api/health');
    expect(res.status()).toBe(200);
    const body = await res.json();
    expect(body.status).toBe('ok');
    expect(body.backend).toBe('flask');
    expect(body.database).toBe('ok');
    expect(body.models_loaded.classification).toBe(true);
    expect(body.models_loaded.clustering).toBe(true);
    expect(body.models_loaded.regression).toBe(true);
  });

  test('D2 endpoint protected tanpa token ditolak 401', async ({ request }) => {
    const res = await request.get('/api/predictions?limit=1');
    expect(res.status()).toBe(401);
  });
});
