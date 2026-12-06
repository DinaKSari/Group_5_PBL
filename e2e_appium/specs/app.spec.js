/**
 * Appium E2E — LettuGrow / Smart Farming (Flutter Android)
 * ------------------------------------------------------------------
 * SUMBER LOCATOR: teks yang TERVERIFIKASI dari kode Flutter (audit lib/),
 * bukan tebakan. Flutter TIDAK punya Semantics / widget key, jadi locator
 * memakai @text dari teks yang memang dirender aplikasi.
 *
 * CATATAN:
 * - Seluruh locator bertanda TODO_RUNTIME belum diverifikasi dari UI
 *   perangkat karena HP sedang terputus saat penulisan ini.
 * - Test TIDAK boleh diklaim PASS hanya karena aplikasi terbuka.
 * - Setiap test punya assertion terhadap kondisi aktual di layar.
 */

const EMAIL = process.env.TEST_EMAIL;
const PASSWORD = process.env.TEST_PASSWORD;

/* ---------- helper ---------- */

/**
 * Ambil semua teks dari UI hierarchy dalam SATU request (cepat).
 * Flutter merender semantics tree sebagai XML; regex text="..." cukup.
 */
async function textsOnScreen() {
  try {
    const xml = await browser.getPageSource();
    const matches = xml.match(/text="([^"]*)"/g) || [];
    return matches
      .map((m) => m.replace(/^text="/, '').replace(/"$/, '').trim())
      .filter(Boolean);
  } catch (_) {
    return [];
  }
}

async function hasText(pattern, timeout = 6000) {
  const deadline = Date.now() + timeout;
  let texts = await textsOnScreen();
  let found = texts.some((t) => pattern.test(t));
  while (!found && Date.now() < deadline) {
    await browser.pause(400);
    texts = await textsOnScreen();
    found = texts.some((t) => pattern.test(t));
  }
  return { found, texts };
}

/** Klik elemen berdasarkan teks; satu locate + klik. */
async function tapText(pattern, timeout = 8000) {
  const deadline = Date.now() + timeout;
  while (Date.now() < deadline) {
    const texts = await textsOnScreen();
    const target = texts.find((t) => pattern.test(t));
    if (target) {
      const escaped = target.replace(/"/g, '\\"');
      const el = await $(`//*[@text="${escaped}"]`);
      try {
        await el.waitForDisplayed({ timeout: 3000 });
        await el.click();
        return true;
      } catch (_) {}
    }
    await browser.pause(400);
  }
  return false;
}

async function shot(name) {
  await browser.saveScreenshot(path.join(SCREENSHOT_DIR, name));
}

/* PATH disiapkan oleh wdio.conf.js; deklarasikan ulang untuk spec */
const path = require('path');
const SCREENSHOT_DIR = path.join(__dirname, '..', 'screenshots');

/* ---------- test ---------- */

describe('Testing 4 — Appium E2E Android', () => {
  /**
   * Appium tidak selalu membawa aplikasi ke foreground saat session baru
   * (perangkat bisa berada di launcher). Aktifkan eksplisit di awal.
   */
  before(async () => {
    try {
      await browser.activateApp('com.lettgrow.app');
    } catch (_) {
      await browser.startActivity('com.lettgrow.app', 'com.lettgrow.app.MainActivity');
    }
    await browser.pause(4000);
  });

  /** TC-001 — Launch aplikasi */
  it('TC-001 Membuka aplikasi & berada di foreground', async () => {
    let pkg = await browser.getCurrentPackage();
    let state = await browser.queryAppState('com.lettgrow.app');
    if (pkg !== 'com.lettgrow.app' || ![3, 4].includes(state)) {
      await browser.activateApp('com.lettgrow.app');
      await browser.pause(3000);
      pkg = await browser.getCurrentPackage();
      state = await browser.queryAppState('com.lettgrow.app');
    }
    expect(pkg).toBe('com.lettgrow.app');
    // 3 = foreground, 4 = foreground + modal
    expect([3, 4]).toContain(state);
    const { found } = await hasText(/LettuGrow|Selada|Petani|Masuk|Lewati|Mulai|Menyiapkan/, 10000);
    expect(found).toBe(true);
    await shot('01-launch.png');
  });

  /** TC-002 — Onboarding / guest */
  it('TC-002 Masuk sebagai tamu menampilkan Beranda', async () => {
    // Jika session tersimpan dan sudah di home, tidak perlu klik guest.
    let { found } = await hasText(/Mulai Prediksi Baru|PARAMETER KRITIS/, 4000);
    if (!found) {
      // TODO_RUNTIME: teks "Masuk Langsung sebagai Tamu" berasal dari splash_page.dart.
      const tapped = await tapText(/Masuk Langsung sebagai Tamu/, 8000);
      expect(tapped).toBe(true);
      ({ found } = await hasText(/Mulai Prediksi Baru|PARAMETER KRITIS/, 8000));
    }
    expect(found).toBe(true);
    await shot('02-guest-home.png');
  });

  /** TC-003 — Registrasi */
  it('TC-003 Halaman registrasi menampilkan field & tombol daftar', async () => {
    // TODO_RUNTIME: alur ke register belum diverifikasi di perangkat.
    // Berdasarkan kode: register_page.dart punya field Email, Kata Sandi,
    // dan tombol "Daftar". Navigasi dari login via "Daftar Sekarang".
    await browser.back().catch(() => {});
    await browser.pause(1000);
    const hasLogin = await hasText(/Masuk ke Kebun|Selamat Datang, Petani/, 8000);
    if (hasLogin.found) {
      const tapped = await tapText(/Daftar Sekarang/, 10000);
      expect(tapped).toBe(true);
    }
    const { found, texts } = await hasText(/Daftar|Email|Kata Sandi/, 8000);
    expect(found).toBe(true);
    // Assertion lebih kuat: harus ada tombol/teks "Daftar" (bukan sekadar app terbuka)
    expect(texts.some((t) => /Daftar/i.test(t))).toBe(true);
    await shot('03-register.png');
  });

  /** TC-004 — Login */
  it('TC-004 Login dengan kredensial valid menampilkan Beranda', async () => {
    expect(EMAIL).toBeTruthy();
    expect(PASSWORD).toBeTruthy();

    // Kembali ke login bila perlu (logout lewat profil diverifikasi TC-011).
    const atHome = await hasText(/Mulai Prediksi Baru/, 4000);
    if (atHome.found) {
      // sudah login — pastikan session akun, bukan guest
      const { found } = await hasText(/Halo, Petani/, 6000);
      expect(found).toBe(true);
      await shot('04-login.png');
      return;
    }

    const { found: onLogin } = await hasText(/Masuk ke Kebun|Email Petani/, 8000);
    expect(onLogin).toBe(true);

    const fields = await $$('android.widget.EditText');
    expect(fields.length).toBeGreaterThanOrEqual(2);
    await fields[0].setValue(EMAIL);
    await fields[1].setValue(PASSWORD);

    const submitted = await tapText(/Masuk ke Kebun/, 10000);
    expect(submitted).toBe(true);

    const { found: home } = await hasText(/Mulai Prediksi Baru|Halo, Petani/, 12000);
    expect(home).toBe(true);
    await shot('04-login.png');
  });

  /** TC-005 — Validasi login */
  it('TC-005 Login dengan kata sandi salah menampilkan pesan error', async () => {
    // TODO_RUNTIME: pastikan sudah di halaman login sebelum test ini.
    const onLogin = await hasText(/Masuk ke Kebun|Email Petani/, 8000);
    if (!onLogin.found) {
      // Jika sedang login, logout dulu lewat Profil (TC-011)
      const tab = await tapText(/Profil/, 10000);
      expect(tab).toBe(true);
      const out = await tapText(/Keluar dari Akun/, 10000);
      expect(out).toBe(true);
      const yes = await tapText(/Ya, Keluar/, 10000);
      expect(yes).toBe(true);
    }

    const fields = await $$('android.widget.EditText');
    expect(fields.length).toBeGreaterThanOrEqual(2);
    await fields[0].setValue(EMAIL);
    await fields[1].setValue('salah-password-12345');
    expect(await tapText(/Masuk ke Kebun/, 10000)).toBe(true);

    const { found: err } = await hasText(/Email atau kata sandi salah|Login gagal/, 8000);
    expect(err).toBe(true);
    await shot('05-login-invalid.png');
  });

  /** TC-006 — Dashboard */
  it('TC-006 Dashboard menampilkan kartu pemantauan & parameter kritis', async () => {
    const { found } = await hasText(/Mulai Prediksi Baru|Catat Parameter Kebun/, 8000);
    expect(found).toBe(true);
    const { found: krit } = await hasText(/PARAMETER KRITIS/, 10000);
    expect(krit).toBe(true);
    await shot('06-dashboard.png');
  });

  /** TC-007 — Form prediksi */
  it('TC-007 Form prediksi menampilkan lokasi & tombol prediksi', async () => {
    expect(await tapText(/Prediksi/, 10000)).toBe(true);
    const { found } = await hasText(/Form Prediksi Panen|Lokasi Tanam/, 8000);
    expect(found).toBe(true);
    const { found: btn } = await hasText(/Prediksi Waktu Panen/, 10000);
    expect(btn).toBe(true);
    await shot('07-prediction-form.png');
  });

  /** TC-008 — Proses prediksi ML */
  it('TC-008 Submit prediksi menghasilkan respons (hasil atau error valid)', async () => {
    // Pastikan di form
    const form = await hasText(/Form Prediksi Panen|Prediksi Waktu Panen/, 8000);
    expect(form.found).toBe(true);

    // Field lokasi wajib; TODO_RUNTIME: isi via EditText jika tersedia.
    const fields = await $$('android.widget.EditText');
    if (fields.length > 0) await fields[0].setValue('Kebun Appium');

    expect(await tapText(/Prediksi Waktu Panen/, 10000)).toBe(true);

    // Assertion: hasil ATAU pesan gagal yang sah — bukan sekadar tombol diklik.
    const { found: result } = await hasText(
      /Hasil Prediksi Panen|Hari Lagi|Prediksi gagal|Masuk untuk menyimpan/,
      25000,
    );
    expect(result).toBe(true);
    await shot('08-prediction-process.png');
  });

  /** TC-009 — Hasil prediksi ML */
  it('TC-009 Hasil prediksi menampilkan angka hari & fase tanaman', async () => {
    const { found, texts } = await hasText(/Hasil Prediksi Panen|Hari Lagi|Fase Tanaman/, 8000);
    expect(found).toBe(true);
    // Assertion lebih kuat: harus ada angka hari (hari lagi / panen)
    expect(texts.some((t) => /\d+\s*(Hari|PANEN)/.test(t))).toBe(true);
    await shot('09-prediction-result.png');
  });

  /** TC-010 — Riwayat prediksi */
  it('TC-010 Riwayat menampilkan data atau empty state', async () => {
    expect(await tapText(/Riwayat/, 10000)).toBe(true);
    const { found, texts } = await hasText(/Riwayat Prediksi|Tidak ada riwayat|HARI LAGI|PANEN/, 8000);
    expect(found).toBe(true);
    expect(
      texts.some((t) => /Riwayat Prediksi|Tidak ada riwayat/i.test(t)),
    ).toBe(true);
    await shot('10-history.png');
  });

  /** TC-011 — Profil & logout */
  it('TC-011 Profil terbuka & logout kembali ke login', async () => {
    expect(await tapText(/Profil/, 10000)).toBe(true);
    const { found } = await hasText(/Profil Pengguna|Petani/, 8000);
    expect(found).toBe(true);
    await shot('11-profile.png');

    expect(await tapText(/Keluar dari Akun/, 10000)).toBe(true);
    expect(await tapText(/Ya, Keluar/, 10000)).toBe(true);

    const { found: login } = await hasText(/Masuk ke Kebun|Selamat Datang, Petani/, 8000);
    expect(login).toBe(true);
    await shot('12-logout.png');
  });
});
