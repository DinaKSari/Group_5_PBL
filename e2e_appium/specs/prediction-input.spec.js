
describe('Appium E2E - Input Form Prediksi', () => {
    it('TC-PRED-002 Memeriksa input Lokasi Tanam dan slider prediksi', async () => {
        await browser.activateApp('com.lettgrow.app');
        await browser.pause(1500);

        // Pastikan halaman Prediksi terbuka
        const form = await $('~Form Prediksi Panen');
        await form.waitForDisplayed({ timeout: 10000 });

        // Periksa input Lokasi Tanam
        const lokasi = await $('android=new UiSelector().className("android.widget.EditText")');
        await expect(lokasi).toBeDisplayed();

        await lokasi.setValue('Kebun Percobaan 1');

        const lokasiValue = await lokasi.getText();
        console.log('Nilai Lokasi Tanam:', lokasiValue);

        // Periksa slider Umur Selada
        const sliders = await $$('android.widget.SeekBar');

        console.log('Jumlah slider ditemukan:', sliders.length);
        expect(sliders.length).toBeGreaterThanOrEqual(2);

        // Periksa tombol prediksi
        const tombolPrediksi = await $('~Prediksi Waktu Panen');
        await expect(tombolPrediksi).toBeDisplayed();

        await browser.saveScreenshot('./screenshots/prediction-input.png');

        console.log('TC-PRED-002 PASS: Input lokasi dan slider berhasil ditemukan');
    });
});
