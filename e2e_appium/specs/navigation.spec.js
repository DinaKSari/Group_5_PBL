
describe('Appium E2E - Navigasi Smart Farming', () => {
    it('TC-NAV-001 Berpindah dari Dashboard ke tab Prediksi', async () => {
        // Buka aplikasi
        await browser.activateApp('com.lettgrow.app');
        await browser.pause(1500);

        // Pastikan kembali ke Beranda
        const beranda = await $('~Beranda\nTab 1 of 4');
        await beranda.waitForDisplayed({ timeout: 10000 });
        await beranda.click();

        await browser.pause(1000);

        // Klik tab Prediksi
        const prediksi = await $('~Prediksi\nTab 2 of 4');
        await prediksi.waitForDisplayed({ timeout: 10000 });
        await prediksi.click();

        // Verifikasi halaman Prediksi
        const formPrediksi = await $('~Form Prediksi Panen');
        await formPrediksi.waitForDisplayed({ timeout: 10000 });

        console.log('TC-NAV-001 PASS: Berhasil membuka halaman Prediksi');
    });
});
