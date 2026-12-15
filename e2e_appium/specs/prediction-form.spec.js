
describe('Appium E2E - Form Prediksi Smart Farming', () => {
    it('TC-PRED-001 Memastikan Form Prediksi ditampilkan', async () => {
        await browser.activateApp('com.lettgrow.app');
        await browser.pause(2000);

        const xml = await browser.getPageSource();

        const elements = [
            'Form Prediksi Panen',
            'Info Penanaman',
            'Tanggal Input Prediksi',
            'Prediksi Waktu Panen'
        ];

        for (const element of elements) {
            expect(xml).toContain(element);
            console.log(`PASS: ${element} ditemukan`);
        }

        await browser.saveScreenshot(
            './screenshots/prediction-form.png'
        );

        console.log(
            'TC-PRED-001 PASS: Form Prediksi berhasil ditampilkan'
        );
    });
});
